import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/branding/brand_assets.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'test_app.dart';

/// One scripted answer of [FakeApi].
final class FakeResponse {
  const FakeResponse.json(this.status, this.body, {this.gate})
    : networkError = false;

  /// A problem+json answer with [code], as the API sends it.
  FakeResponse.problem(this.status, String code, {this.gate})
    : body = <String, Object?>{
        'type': 'urn:cimhans-care:problem:$code',
        'title': 'Synthetic problem $code',
        'status': status,
        'code': code,
        'requestId': 'synthetic-request-id',
      },
      networkError = false;

  /// No answer at all, as without a connection.
  const FakeResponse.network()
    : status = 0,
      body = null,
      gate = null,
      networkError = true;

  const FakeResponse.noContent()
    : status = 204,
      body = null,
      gate = null,
      networkError = false;

  final int status;
  final Object? body;
  final bool networkError;

  /// When set, the answer waits until this completes (to test answers that arrive late).
  final Future<void>? gate;
}

/// A request [FakeApi] received.
final class RecordedRequest {
  const RecordedRequest(
    this.method,
    this.path,
    this.query,
    this.authorization,
    this.body,
  );

  final String method;
  final String path;
  final Map<String, String> query;
  final String? authorization;

  /// The decoded JSON body, if any.
  final Object? body;

  @override
  String toString() => '$method $path';
}

/// The API for tests: answers `METHOD /path` with scripted responses, in order (the last one
/// repeats), and records every request. Nothing goes to the network. Unscripted requests get
/// `404 not_found`.
final class FakeApi implements HttpClientAdapter {
  final Map<String, List<FakeResponse>> _responses =
      <String, List<FakeResponse>>{};
  final List<RecordedRequest> requests = <RecordedRequest>[];

  void on(String method, String path, FakeResponse response) =>
      (_responses['$method $path'] ??= <FakeResponse>[]).add(response);

  /// Replaces whatever was scripted for `method path`.
  void only(String method, String path, FakeResponse response) =>
      _responses['$method $path'] = <FakeResponse>[response];

  Iterable<RecordedRequest> requestsTo(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.data;
    requests.add(
      RecordedRequest(
        options.method,
        options.uri.path,
        options.uri.queryParameters,
        options.headers['Authorization'] as String?,
        data is String && data.isNotEmpty ? json.decode(data) : data,
      ),
    );
    final queue = _responses['${options.method} ${options.uri.path}'];
    final response = queue == null || queue.isEmpty
        ? FakeResponse.problem(404, 'not_found')
        : (queue.length > 1 ? queue.removeAt(0) : queue.first);
    await response.gate;
    if (response.networkError) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'synthetic: no connection',
      );
    }
    final body = response.body;
    return ResponseBody.fromString(
      body == null ? '' : json.encode(body),
      response.status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[
          if (response.status >= 400)
            'application/problem+json'
          else
            Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Overrides that run the real session, router and API client against [auth] and [api].
List<Override> fakeBackendOverrides(
  AuthGateway auth,
  FakeApi api, {
  AppConfig? config,
}) {
  final appConfig = config ?? devConfig;
  return <Override>[
    appConfigProvider.overrideWithValue(appConfig),
    brandAssetsAvailableProvider.overrideWithValue(
      const AsyncData<bool>(false),
    ),
    ...authAndApiOverrides(auth, api, config: appConfig),
  ];
}

/// Only the identity provider and the API client (with the real token interceptor), for
/// screens pumped with `pumpRouterApp`, which sets the configuration itself.
List<Override> authAndApiOverrides(
  AuthGateway auth,
  FakeApi api, {
  AppConfig? config,
}) {
  final appConfig = config ?? devConfig;
  return <Override>[
    authGatewayProvider.overrideWithValue(auth),
    dioProvider.overrideWith((ref) {
      final dio = Dio(BaseOptions(baseUrl: appConfig.apiBaseUrl.toString()))
        ..httpClientAdapter = api;
      dio.interceptors.add(
        BearerTokenInterceptor(auth, apiOrigin: appConfig.apiBaseUrl),
      );
      return dio;
    }),
  ];
}

// Synthetic API bodies (docs/04-api-spec.md M02 table). Fictional people only.

Map<String, Object?> meBody({
  String accountType = 'parent',
  List<String> permissions = const <String>['profile.manage_own'],
  bool mfaRequired = false,
  bool mfaSatisfied = false,
  List<Map<String, Object?>> pendingConsents = const <Map<String, Object?>>[],
  String fullName = 'Sample Parent',
  String email = 'sample.parent@example.com',
}) => <String, Object?>{
  'id': '00000000-0000-4000-8000-0000000000aa',
  'accountType': accountType,
  'fullName': fullName,
  'email': email,
  'emailVerified': true,
  'phoneE164': null,
  'phoneVerified': false,
  'preferredLanguage': 'en',
  'roles': <String>[accountType == 'parent' ? 'parent' : 'therapist'],
  'permissions': permissions,
  'mfaRequired': mfaRequired,
  'mfaSatisfied': mfaSatisfied,
  'pendingConsents': pendingConsents,
};

Map<String, Object?> documentBody(
  String id, {
  String kind = 'privacy_notice',
  String title = 'Sample privacy notice',
  int version = 1,
  bool isPlaceholder = true,
}) => <String, Object?>{
  'id': id,
  'kind': kind,
  'version': version,
  'language': 'en',
  'title': title,
  'isPlaceholder': isPlaceholder,
  'body': 'NOT LEGAL TEXT. Synthetic text of $title.',
};

Map<String, Object?> documentSummary(Map<String, Object?> document) =>
    <String, Object?>{
      for (final entry in document.entries)
        if (entry.key != 'body') entry.key: entry.value,
    };

/// The two documents every account requires, as placeholders.
final List<Map<String, Object?>> requiredDocuments = <Map<String, Object?>>[
  documentBody('00000000-0000-4000-8000-0000000000d1'),
  documentBody(
    '00000000-0000-4000-8000-0000000000d2',
    kind: 'terms_of_use',
    title: 'Sample terms of use',
  ),
];

Map<String, Object?> documentList(List<Map<String, Object?>> documents) =>
    <String, Object?>{'items': documents};

/// A privacy request as `GET /me/privacy-requests` lists it (AUTH-13).
Map<String, Object?> privacyRequestBody(
  String id, {
  String kind = 'access',
  String status = 'submitted',
  String? details,
  String createdAt = '2026-12-22T11:00:00.000Z',
  String? closedAt,
}) => <String, Object?>{
  'id': id,
  'kind': kind,
  'status': status,
  'details': details,
  'patientId': null,
  'createdAt': createdAt,
  'closedAt': closedAt,
};

Map<String, Object?> privacyRequestPage(
  List<Map<String, Object?>> items, {
  String? nextCursor,
}) => <String, Object?>{'items': items, 'nextCursor': nextCursor};

/// Three requests in different states, newest first, with synthetic text only.
final List<Map<String, Object?>> samplePrivacyRequests = <Map<String, Object?>>[
  privacyRequestBody(
    '00000000-0000-4000-8000-0000000000e3',
    kind: 'correction',
    details: 'Synthetic: the spelling of my name is wrong.',
    createdAt: '2026-12-22T11:00:00.000Z',
  ),
  privacyRequestBody(
    '00000000-0000-4000-8000-0000000000e2',
    status: 'in_review',
    createdAt: '2026-12-15T04:15:00.000Z',
  ),
  privacyRequestBody(
    '00000000-0000-4000-8000-0000000000e1',
    kind: 'grievance',
    status: 'completed',
    details: 'Synthetic complaint text.',
    createdAt: '2026-11-30T09:45:00.000Z',
    closedAt: '2026-12-02T06:30:00.000Z',
  ),
];
