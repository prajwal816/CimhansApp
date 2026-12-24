import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// One field the API refused, with the API's reason (`errors[]` of a problem).
@immutable
final class ApiFieldError {
  const ApiFieldError(this.field, this.message);

  final String field;
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ApiFieldError &&
      other.field == field &&
      other.message == message;

  @override
  int get hashCode => Object.hash(field, message);
}

/// A failed API call in the app's terms: the problem `code` the API returned
/// (`docs/04-api-spec.md` §2), or one of the app's own codes when no problem came back.
@immutable
final class ApiProblem implements Exception {
  const ApiProblem({
    required this.code,
    this.status,
    this.title,
    this.requestId,
    this.errors = const <ApiFieldError>[],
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
        errors: _fieldErrors(data['errors']),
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

  /// The fields a `422` refused, if the API named them.
  final List<ApiFieldError> errors;

  static List<ApiFieldError> _fieldErrors(Object? value) => <ApiFieldError>[
    if (value is List)
      for (final item in value)
        if (item is Map && item['field'] is String && item['message'] is String)
          ApiFieldError(item['field'] as String, item['message'] as String),
  ];

  @override
  bool operator ==(Object other) =>
      other is ApiProblem &&
      other.code == code &&
      other.status == status &&
      other.title == title &&
      other.requestId == requestId &&
      listEquals(other.errors, errors);

  @override
  int get hashCode =>
      Object.hash(code, status, title, requestId, Object.hashAll(errors));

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
