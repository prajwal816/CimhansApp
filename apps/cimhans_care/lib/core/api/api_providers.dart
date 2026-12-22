import 'package:cimhans_api/cimhans_api.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// HTTP transport for the generated client. Nothing is logged: requests and responses can
/// contain personal or clinical information. Every request carries the signed-in user's
/// Firebase ID token; this client talks only to the API at [AppConfig.apiBaseUrl].
final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl.toString(),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  dio.interceptors.add(
    BearerTokenInterceptor(
      ref.watch(authGatewayProvider),
      apiOrigin: config.apiBaseUrl,
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

/// Adds `Authorization: Bearer <ID token>` while someone is signed in. The token comes from the
/// Firebase SDK, which refreshes it; it is never stored or logged here.
///
/// Requests to any origin other than the API's are refused, so the token cannot reach another
/// server. When no current token can be had (offline, or the sign-in was revoked), the request
/// fails with the [AuthFailure] as its error instead of going out without one.
final class BearerTokenInterceptor extends Interceptor {
  BearerTokenInterceptor(this._auth, {required this._apiOrigin});

  final AuthGateway _auth;
  final Uri _apiOrigin;

  bool _isApi(Uri uri) =>
      uri.scheme == _apiOrigin.scheme &&
      uri.host == _apiOrigin.host &&
      uri.port == _apiOrigin.port;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isApi(options.uri)) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'This client sends requests to the API only.',
        ),
      );
      return;
    }
    try {
      final token = await _auth.idToken();
      if (token != null) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } on AuthFailure catch (failure) {
      handler.reject(DioException(requestOptions: options, error: failure));
    }
  }
}

/// The generated API client (`packages/cimhans_api`).
final cimhansApiProvider = Provider<CimhansApi>(
  (ref) => CimhansApi(ref.watch(dioProvider)),
);

/// Result of calling `GET /api/v1/health/live`.
sealed class HealthCheckResult {
  const HealthCheckResult();
}

final class HealthCheckOk extends HealthCheckResult {
  const HealthCheckOk(this.status);

  /// The status the API reported, for example `ok`.
  final String status;
}

final class HealthCheckFailed extends HealthCheckResult {
  const HealthCheckFailed();
}

/// Checks that the API answers. Used by the `dev` diagnostics screen.
abstract interface class HealthCheck {
  Future<HealthCheckResult> checkLive();
}

final class ApiHealthCheck implements HealthCheck {
  const ApiHealthCheck(this._api);

  final CimhansApi _api;

  @override
  Future<HealthCheckResult> checkLive() async {
    try {
      final response = await _api.health.healthLive();
      return HealthCheckOk(response.status.value);
    } on DioException {
      return const HealthCheckFailed();
    } on FormatException {
      return const HealthCheckFailed();
    } on TypeError {
      // The response did not have the shape the contract promises.
      return const HealthCheckFailed();
    }
  }
}

final healthCheckProvider = Provider<HealthCheck>(
  (ref) => ApiHealthCheck(ref.watch(cimhansApiProvider)),
);
