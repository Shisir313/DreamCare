import 'package:derma_care/core/network/api_client.dart';
import 'package:derma_care/core/routing/app_router.dart';
import 'package:derma_care/core/routing/route_names.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('doctor prescription details do not use patient navigation', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(_PrescriptionApiClient()),
      ],
    );
    addTearDown(container.dispose);
    final router = container.read(appRouterProvider);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.go(RouteNames.prescriptionDetailPath('rx-1'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    router.go(RouteNames.doctorPrescriptionDetailPath('rx-1'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomNavigationBar), findsNothing);
  });
}

class _PrescriptionApiClient extends ApiClient {
  _PrescriptionApiClient() : super(dio: Dio());

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    if (path != '/prescriptions/rx-1/') {
      throw StateError('Unexpected GET $path');
    }

    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{
        'id': 'rx-1',
        'doctorId': 'doctor-1',
        'userId': 'patient-1',
        'medications': const [],
        'diagnosis': 'Test diagnosis',
        'prescribedDate': '2026-12-06T09:00:00Z',
        'status': 'active',
        'version': 1,
        'isPublished': true,
      } as T,
    );
  }
}
