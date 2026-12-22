import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/features/dev/diagnostics_page.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

/// Answers like the backend's `GET /api/v1/health/live`, without a network.
final class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;
  final List<String> requested = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requested.add('${options.method} ${options.uri}');
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(String body, int status) => ResponseBody.fromString(
  body,
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>['application/json'],
  },
);

void main() {
  group('ApiHealthCheck (generated client)', () {
    test('calls GET /api/v1/health/live on the configured origin', () async {
      final adapter = _FakeAdapter((_) => _json('{"status":"ok"}', 200));
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
        ..httpClientAdapter = adapter;
      final result = await ApiHealthCheck(CimhansApi(dio)).checkLive();
      expect(result, isA<HealthCheckOk>());
      expect((result as HealthCheckOk).status, 'ok');
      expect(adapter.requested, <String>[
        'GET http://localhost:3000/api/v1/health/live',
      ]);
    });

    test(
      'reports a failure for errors, unexpected statuses and bodies',
      () async {
        for (final respond in <ResponseBody Function(RequestOptions)>[
          (_) => _json('{"status":"ok"}', 503),
          (_) => _json('{"status":"unknown"}', 200),
          (_) => _json('[]', 200),
          (options) => throw DioException.connectionError(
            requestOptions: options,
            reason: 'synthetic connection failure',
          ),
        ]) {
          final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000'))
            ..httpClientAdapter = _FakeAdapter(respond);
          expect(
            await ApiHealthCheck(CimhansApi(dio)).checkLive(),
            isA<HealthCheckFailed>(),
          );
        }
      },
    );
  });

  group('DiagnosticsPage', () {
    testWidgets('shows the configuration and a healthy API', (tester) async {
      await pumpThemed(
        tester,
        const DiagnosticsPage(),
        overrides: [
          healthCheckProvider.overrideWithValue(
            _StubHealthCheck(const HealthCheckOk('ok')),
          ),
        ],
      );
      expect(find.text('dev'), findsOneWidget);
      expect(find.text('http://localhost:3000'), findsOneWidget);
      await tester.tap(find.text('Check the API'));
      await tester.pumpAndSettle();
      expect(find.text('The API is reachable (status: ok).'), findsOneWidget);
    });

    testWidgets('shows when the API cannot be reached', (tester) async {
      await pumpThemed(
        tester,
        const DiagnosticsPage(),
        overrides: [
          healthCheckProvider.overrideWithValue(
            _StubHealthCheck(const HealthCheckFailed()),
          ),
        ],
      );
      await tester.tap(find.text('Check the API'));
      await tester.pumpAndSettle();
      expect(find.text('The API could not be reached.'), findsOneWidget);
    });

    testWidgets('shows progress while checking', (tester) async {
      final pending = Completer<HealthCheckResult>();
      await pumpThemed(
        tester,
        const DiagnosticsPage(),
        overrides: [
          healthCheckProvider.overrideWithValue(
            _StubHealthCheck.pending(pending.future),
          ),
        ],
      );
      await tester.tap(find.text('Check the API'));
      await tester.pump();
      expect(find.text('Checking…'), findsOneWidget);
      pending.complete(const HealthCheckOk('ok'));
      await tester.pumpAndSettle();
      expect(find.text('Checking…'), findsNothing);
    });
  });
}

final class _StubHealthCheck implements HealthCheck {
  _StubHealthCheck(HealthCheckResult result) : _result = Future.value(result);

  _StubHealthCheck.pending(this._result);

  final Future<HealthCheckResult> _result;

  @override
  Future<HealthCheckResult> checkLive() => _result;
}
