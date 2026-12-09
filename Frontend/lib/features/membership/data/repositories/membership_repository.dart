import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../domain/models/membership_data.dart';

/// Provides the [MembershipRepository] backed by the shared [ApiClient].
final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return MembershipRepository(apiClient: ref.read(apiClientProvider));
});

/// Fetches all publicly available membership plans.
final membershipPlansProvider = FutureProvider<List<MembershipPlan>>((ref) {
  return ref.read(membershipRepositoryProvider).getPlans();
});

/// Fetches the authenticated user's current membership record, if one exists.
final currentMembershipProvider = FutureProvider<MembershipRecord?>((ref) {
  return ref.read(membershipRepositoryProvider).getCurrentMembership();
});

/// Repository for membership plan discovery, selection, and Khalti checkout flows.
class MembershipRepository {
  /// Creates a [MembershipRepository] using the given [apiClient].
  const MembershipRepository({required this.apiClient});

  /// HTTP client used for membership and payment API requests.
  final ApiClient apiClient;

  /// Retrieves all available membership plans from the public plans endpoint.
  Future<List<MembershipPlan>> getPlans() async {
    final response = await apiClient.getPublic<dynamic>('/memberships/plans/');
    if (response.data is! List) {
      throw const FormatException('Expected a membership plan array.');
    }
    return (response.data as List)
        .map(
          (item) =>
              MembershipPlan.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  /// Returns the user's current membership record, or `null` if none is assigned.
  Future<MembershipRecord?> getCurrentMembership() async {
    final response = await apiClient.get<dynamic>('/memberships/current/');
    final data = response.data;
    // The backend may return an empty or plan-less payload when the user has no active membership.
    if (data is! Map || data['plan'] is! Map) return null;
    return MembershipRecord.fromJson(Map<String, dynamic>.from(data));
  }

  /// Selects a membership plan identified by [planCode] for the current user.
  Future<MembershipRecord> selectPlan(String planCode) async {
    final response = await apiClient.post<dynamic>(
      '/memberships/select/',
      data: {'plan_code': planCode},
    );
    if (response.data is! Map) {
      throw const FormatException('Expected a selected membership object.');
    }
    return MembershipRecord.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  /// Creates a payment order for [membershipId] and returns the generated order ID.
  Future<String> createPaymentOrder(String membershipId) async {
    final response = await apiClient.post<dynamic>(
      '/payments/orders/create/',
      data: {'membership_id': membershipId},
    );
    final data = response.data;
    if (data is! Map || data['id'] == null) {
      throw const FormatException('The payment order response has no ID.');
    }
    return data['id'].toString();
  }

  /// Initiates a Khalti checkout session for [orderId] and returns its launch details.
  Future<PaymentCheckout> initiateKhaltiCheckout(String orderId) async {
    final response = await apiClient.post<dynamic>(
      '/payments/checkout/initiate/',
      data: {'order_id': orderId, 'gateway': 'khalti'},
    );
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('Expected a checkout response object.');
    }
    final paymentUrl = data['payment_url']?.toString();
    final reference = data['pidx']?.toString();
    // Both the checkout URL and Khalti pidx reference are required to launch and later verify payment.
    if (paymentUrl == null ||
        paymentUrl.isEmpty ||
        reference == null ||
        reference.isEmpty) {
      throw const FormatException(
        'The checkout response is missing its payment URL or reference.',
      );
    }
    return PaymentCheckout(paymentUrl: paymentUrl, attemptReference: reference);
  }

  /// Verifies a Khalti payment attempt using its [attemptReference] (`pidx`).
  Future<Map<String, dynamic>> verifyPayment(String attemptReference) async {
    final response = await apiClient.post<dynamic>(
      '/payments/verify/',
      data: {'attempt_reference': attemptReference},
    );
    if (response.data is! Map) {
      throw const FormatException('Expected a payment verification response.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }
}
