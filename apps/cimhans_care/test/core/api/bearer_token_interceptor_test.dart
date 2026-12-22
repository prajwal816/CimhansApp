import 'dart:typed_data';

import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_auth_gateway.dart';
import '../../helpers/test_app.dart';

/// Answers every request with `{}` and remembers it; nothing goes to the network.
final class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{}',
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const signedIn = AuthAccount(
    uid: 'synthetic-uid',
    email: 'sample.person@example.com',
    emailVerified: true,
  );

  late _RecordingAdapter adapter;
  late FakeAuthGateway auth;
  late Dio dio;

  setUp(() {
    adapter = _RecordingAdapter();
    auth = FakeAuthGateway(account: signedIn);
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(devConfig),
        authGatewayProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    dio = container.read(dioProvider)..httpClientAdapter = adapter;
  });

  test('requests to the API carry the ID token', () async {
    await dio.get<Object?>('/api/v1/me');
    expect(
      adapter.requests.single.uri.toString(),
      'http://localhost:3000/api/v1/me',
    );
    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer ${FakeAuthGateway.token}',
    );
  });

  test('signed out, requests go without an Authorization header', () async {
    auth.emit(null);
    await dio.get<Object?>('/api/v1/consent-documents/current');
    expect(
      adapter.requests.single.headers.containsKey('Authorization'),
      isFalse,
    );
  });

  test(
    'requests to any other origin are refused before they are sent',
    () async {
      for (final url in <String>[
        'https://other.example.invalid/api/v1/me',
        'https://localhost:3000/api/v1/me',
        'http://localhost:3001/api/v1/me',
        'http://127.0.0.1:3000/api/v1/me',
      ]) {
        await expectLater(
          dio.get<Object?>(url),
          throwsA(isA<DioException>()),
          reason: url,
        );
      }
      expect(adapter.requests, isEmpty);
      expect(auth.calls, isNot(contains('idToken')));
    },
  );

  test('when no token can be had, the request fails instead of going out without one', () async {
    auth.failNext['idToken'] = const AuthFailure(AuthFailureReason.network);
    await expectLater(
      dio.get<Object?>('/api/v1/me'),
      throwsA(
        isA<DioException>().having(
          (error) => error.error,
          'error',
          isA<AuthFailure>().having(
            (failure) => failure.reason,
            'reason',
            AuthFailureReason.network,
          ),
        ),
      ),
    );
    expect(adapter.requests, isEmpty);
  });
}
