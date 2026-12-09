import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../domain/models/prescription.dart';

/// Provides the [PrescriptionsRepository] backed by [apiClientProvider].
final prescriptionsRepositoryProvider = Provider<PrescriptionsRepository>((ref) {
  return PrescriptionsRepository(apiClient: ref.read(apiClientProvider));
});

/// Repository for fetching patient prescriptions from the backend API.
class PrescriptionsRepository {
  /// Creates a [PrescriptionsRepository] using [apiClient].
  const PrescriptionsRepository({required this.apiClient});

  /// HTTP client used to call prescription endpoints.
  final ApiClient apiClient;

  /// Fetches all prescriptions, sorted newest-first, optionally filtered by [status].
  Future<List<Prescription>> getPrescriptions({
    PrescriptionStatus? status,
  }) async {
    final response = await apiClient.get<dynamic>('/prescriptions/');
    final data = response.data;
    if (data is! List) {
      throw const FormatException('Expected a prescription array.');
    }

    final prescriptions = data
        .map(
          (item) => Prescription.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    // Sort newest-first and filter client-side since the endpoint returns the full list.
    prescriptions.sort(
      (a, b) => b.prescribedDate.compareTo(a.prescribedDate),
    );
    if (status == null) return prescriptions;
    return prescriptions.where((item) => item.status == status).toList();
  }

  /// Fetches a single prescription by its [id].
  Future<Prescription> getPrescription(String id) async {
    final response = await apiClient.get<dynamic>('/prescriptions/$id/');
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('Expected a prescription object.');
    }
    return Prescription.fromJson(Map<String, dynamic>.from(data));
  }
}
