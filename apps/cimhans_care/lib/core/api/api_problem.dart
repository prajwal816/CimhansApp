import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// A failed API call in the app's terms: the problem `code` the API returned
/// (`docs/04-api-spec.md` §2), or one of the app's own codes when no problem came back.
@immutable
final class ApiProblem implements Exception {
  const ApiProblem({
    required this.code,
    this.status,
    this.title,
    this.requestId,
  });

  /// The API could not be reached: no connection, a timeout, or no current sign-in token
  /// because the device is offline.
  static const ApiProblem network = ApiProblem(code: networkCode);
  static const String networkCode = 'network';

  /// The API answered, but not in the agreed form.
  static const ApiProblem unexpectedResponse = ApiProblem(
    code: unexpectedResponseCode,
  );
  static const String unexpectedResponseCode = 'unexpected_response';

  factory ApiProblem.fromDio(DioException error) {
    final cause = error.error;
    if (cause is AuthFailure) {
      // The request never left the device: no current token could be had.
      return cause.reason == AuthFailureReason.network
          ? network
          : const ApiProblem(status: 401, code: 'authentication_required');
    }
    final response = error.response;
    if (response == null) {
      return network;
    }
    final data = response.data;
    if (data is Map && data['code'] is String) {
      return ApiProblem(
        status: response.statusCode,
        code: data['code'] as String,
        title: data['title'] is String ? data['title'] as String : null,
        requestId: data['requestId'] is String
            ? data['requestId'] as String
            : null,
      );
    }
    return ApiProblem(
      status: response.statusCode,
      code: unexpectedResponseCode,
    );
  }

  /// The problem `code`, for example `consent_required`.
  final String code;

  /// The HTTP status; null when there was no answer.
  final int? status;

  /// The API's short description, for the error state (`docs/06-ui-spec.md` §7).
  final String? title;

  /// Shown as "Reference: …" so that support can find the request in the server log.
  final String? requestId;

  @override
  bool operator ==(Object other) =>
      other is ApiProblem &&
      other.code == code &&
      other.status == status &&
      other.title == title &&
      other.requestId == requestId;

  @override
  int get hashCode => Object.hash(code, status, title, requestId);

  @override
  String toString() => 'ApiProblem($code, $status)';
}

/// Runs an API call and turns every way it can fail into an [ApiProblem].
Future<T> callApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on DioException catch (error) {
    throw ApiProblem.fromDio(error);
  } on FormatException {
    throw ApiProblem.unexpectedResponse;
  } on TypeError {
    // A response that does not have the shape the contract promises.
    throw ApiProblem.unexpectedResponse;
  } on ArgumentError {
    throw ApiProblem.unexpectedResponse;
  }
}
