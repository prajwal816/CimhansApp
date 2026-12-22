import 'package:cimhans_api/cimhans_api.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// HTTP transport for the generated client. Nothing is logged: requests and responses can
/// contain personal or clinical information. Authentication is added in M02 (Firebase ID token
/// interceptor).
final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl.toString(),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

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
