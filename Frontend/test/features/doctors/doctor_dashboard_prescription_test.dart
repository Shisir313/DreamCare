import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/features/doctors/presentation/screens/doctor_dashboard_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('publishing a prescription closes the dialog cleanly', (
    tester,
  ) async {
    final apiClient = _PrescriptionApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: DoctorDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Prescribe'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Acne');
    await tester.enterText(find.byType(TextField).at(1), 'Topical cream');
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(apiClient.publishedPrescription, isNotNull);
    expect(find.text('Prescription published'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _PrescriptionApiClient extends ApiClient {
  _PrescriptionApiClient() : super(dio: Dio());

  Map<String, dynamic>? publishedPrescription;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final Object data = switch (path) {
      '/consultations/appointments/' => [
        {
          'id': 'appointment-1',
          'doctorId': 'doctor-1',
          'userId': 'patient-1',
          'dateTime': '2026-12-06T09:00:00Z',
          'type': 'in_person',
          'status': 'confirmed',
          'fee': 0,
          'patientName': 'Test Patient',
        },
      ],
      '/prescriptions/' => const <dynamic>[],
      _ => throw StateError('Unexpected GET $path'),
    };
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: data as T,
    );
  }

  @override
  Future<Response<T>> post<T>(String path, {Object? data}) async {
    if (path != '/prescriptions/') {
      throw StateError('Unexpected POST $path');
    }
    publishedPrescription = Map<String, dynamic>.from(data! as Map);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{} as T,
    );
  }
}
