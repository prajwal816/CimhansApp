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
    this.body, {
    this.ifMatch,
  });

  final String method;
  final String path;
  final Map<String, String> query;
  final String? authorization;

  /// The decoded JSON body, if any.
  final Object? body;

  /// The `If-Match` header of a change to a versioned record (M04).
  final String? ifMatch;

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
        ifMatch: options.headers['If-Match'] as String?,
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
}) => <Override>[
  authGatewayProvider.overrideWithValue(auth),
  apiOverride(api, config: config),
];

/// The API client against [api], with the real token interceptor of whatever identity provider
/// the app has (by default none: requests then carry no token).
Override apiOverride(FakeApi api, {AppConfig? config}) {
  final appConfig = config ?? devConfig;
  return dioProvider.overrideWith((ref) {
    final dio = Dio(BaseOptions(baseUrl: appConfig.apiBaseUrl.toString()))
      ..httpClientAdapter = api;
    dio.interceptors.add(
      BearerTokenInterceptor(
        ref.watch(authGatewayProvider),
        apiOrigin: appConfig.apiBaseUrl,
      ),
    );
    return dio;
  });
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
  int? idleLockMinutes,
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
  'idleLockMinutes': idleLockMinutes,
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

// M03: the first screens and the support screen (docs/04-api-spec.md § M03). Synthetic bodies
// for a fixed "now": Wednesday 23 December 2026, 10:00 in the clinic ([sampleNow]).

/// The instant the tests treat as now: 23 Dec 2026, 10:00 IST.
final DateTime sampleNow = DateTime.utc(2026, 12, 23, 4, 30);

const String sampleChildOneId = '00000000-0000-4000-8000-0000000000c1';
const String sampleChildTwoId = '00000000-0000-4000-8000-0000000000c2';
const String sampleChildThreeId = '00000000-0000-4000-8000-0000000000c3';

Map<String, Object?> linkedChild(
  String id,
  String name, {
  String status = 'verified',
}) => <String, Object?>{
  'patientId': id,
  'displayName': name,
  'linkStatus': status,
};

/// The summary of one child, as `GET /parent/dashboard` sends it.
Map<String, Object?> childSummary(
  String id,
  String name, {
  Map<String, Object?>? nextAppointment = const <String, Object?>{
    'id': '00000000-0000-4000-8000-0000000000a1',
    'startsAt': '2026-12-23T09:30:00.000Z',
    'endsAt': '2026-12-23T10:30:00.000Z',
    'status': 'confirmed',
    'mode': 'in_person',
    'serviceName': 'Sample speech therapy',
    'therapistName': 'Sample Speech Therapist',
  },
  int toDo = 2,
  int awaitingFeedback = 1,
  int done = 3,
  String activityTitle = 'Sample picture-naming practice',
  bool empty = false,
}) => <String, Object?>{
  'patientId': id,
  'displayName': name,
  'activities': <String, Object?>{
    'weekStart': '2026-12-21',
    'weekEnd': '2026-12-27',
    'toDo': empty ? 0 : toDo,
    'awaitingFeedback': empty ? 0 : awaitingFeedback,
    'done': empty ? 0 : done,
  },
  'nextAppointment': empty ? null : nextAppointment,
  'dueToday': empty
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'occurrenceId': '00000000-0000-4000-8000-0000000000b1',
            'title': activityTitle,
            'dueAt': '2026-12-23T14:30:00.000Z',
            'status': 'assigned',
          },
        ],
  'recentFeedback': empty
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'id': '00000000-0000-4000-8000-0000000000b2',
            'kind': 'comment',
            'body': 'Synthetic feedback text for $name.',
            'createdAt': '2026-12-22T12:00:00.000Z',
            'activityTitle': activityTitle,
            'authorName': 'Sample Speech Therapist',
          },
        ],
  'careTeam': empty
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'name': 'Sample Speech Therapist',
            'designation': 'Speech therapist',
            'serviceName': 'Sample speech therapy',
          },
        ],
};

/// Two verified children and one the clinic has not verified yet; Sample Child One selected.
Map<String, Object?> parentDashboardBody({
  List<Map<String, Object?>>? children,
  Map<String, Object?>? selected,
  bool noSelection = false,
}) => <String, Object?>{
  'children':
      children ??
      <Map<String, Object?>>[
        linkedChild(sampleChildOneId, 'Sample Child One'),
        linkedChild(sampleChildTwoId, 'Sample Child Two'),
        linkedChild(
          sampleChildThreeId,
          'Sample Child Three',
          status: 'pending',
        ),
      ],
  'selected': noSelection
      ? null
      : selected ?? childSummary(sampleChildOneId, 'Sample Child One'),
};

Map<String, Object?> therapistAppointment(
  String id, {
  required String startsAt,
  required String endsAt,
  String status = 'confirmed',
  String patientName = 'Sample Child One',
}) => <String, Object?>{
  'id': id,
  'startsAt': startsAt,
  'endsAt': endsAt,
  'status': status,
  'mode': 'in_person',
  'serviceName': 'Sample speech therapy',
  'patientId': sampleChildOneId,
  'patientName': patientName,
};

Map<String, Object?> submittedActivity({
  String status = 'submitted',
  String submittedAt = '2026-12-22T13:00:00.000Z',
}) => <String, Object?>{
  'occurrenceId': '00000000-0000-4000-8000-0000000000b3',
  'title': 'Sample picture-naming practice',
  'patientId': sampleChildOneId,
  'patientName': 'Sample Child One',
  'submittedAt': submittedAt,
  'status': status,
};

Map<String, Object?> therapistDashboardBody({
  String clinicalAccess = 'approved',
  bool empty = false,
}) {
  final shown = clinicalAccess == 'approved' && !empty;
  return <String, Object?>{
    'clinicalAccess': clinicalAccess,
    'assignedPatientCount': shown ? 2 : 0,
    'assignedPatients': shown
        ? <Object?>[
            <String, Object?>{
              'patientId': sampleChildOneId,
              'displayName': 'Sample Child One',
              'patientNumber': 'CIM-SAMPLE-0001',
              'services': <String>['Sample speech therapy'],
            },
            <String, Object?>{
              'patientId': sampleChildTwoId,
              'displayName': 'Sample Child Two',
              'patientNumber': null,
              'services': <String>['Sample speech therapy'],
            },
          ]
        : <Object?>[],
    'today': shown
        ? <Object?>[
            therapistAppointment(
              '00000000-0000-4000-8000-0000000000a1',
              startsAt: '2026-12-23T09:30:00.000Z',
              endsAt: '2026-12-23T10:30:00.000Z',
            ),
          ]
        : <Object?>[],
    'upcoming': shown
        ? <Object?>[
            therapistAppointment(
              '00000000-0000-4000-8000-0000000000a2',
              startsAt: '2026-12-28T05:30:00.000Z',
              endsAt: '2026-12-28T06:15:00.000Z',
              status: 'pending',
              patientName: 'Sample Child Two',
            ),
          ]
        : <Object?>[],
    'activeTaskCount': shown ? 3 : 0,
    'awaitingReviewCount': shown ? 1 : 0,
    'awaitingReview': shown ? <Object?>[submittedActivity()] : <Object?>[],
    'recentSubmissions': shown ? <Object?>[submittedActivity()] : <Object?>[],
  };
}

/// Every section and queue, as for a clinic admin. Counts only.
Map<String, Object?> adminDashboardBody({
  bool patients = true,
  bool employees = true,
  bool appointments = true,
  bool therapyActivity = true,
  List<Map<String, Object?>>? queues,
  bool emptyWeek = false,
}) => <String, Object?>{
  'patients': patients
      ? <String, Object?>{'registered': 4, 'active': 3, 'prospective': 1}
      : null,
  'employees': employees
      ? <String, Object?>{
          'active': 6,
          'onLeave': 0,
          'therapistsWithClinicalAccess': 3,
        }
      : null,
  'appointments': appointments
      ? <String, Object?>{
          'today': <String, Object?>{
            'scheduled': 2,
            'completed': 0,
            'noShow': 0,
            'cancelled': 1,
          },
          'thisWeek': emptyWeek ? 0 : 6,
          'pendingRequests': 1,
          'week': <Object?>[
            for (final (day, confirmed, cancelled) in <(int, int, int)>[
              (21, 1, 0),
              (22, 2, 1),
              (23, 2, 1),
              (24, 0, 0),
              (25, 1, 0),
              (26, 0, 0),
              (27, 0, 0),
            ])
              <String, Object?>{
                'date': '2026-12-$day',
                'confirmed': emptyWeek ? 0 : confirmed,
                'cancelled': emptyWeek ? 0 : cancelled,
              },
          ],
        }
      : null,
  'therapyActivity': therapyActivity
      ? <String, Object?>{'activeTasks': 3, 'awaitingReview': 1, 'overdue': 0}
      : null,
  'queues':
      queues ??
      <Map<String, Object?>>[
        <String, Object?>{'kind': 'booking_requests', 'count': 1},
        <String, Object?>{'kind': 'guardian_verifications', 'count': 1},
        <String, Object?>{'kind': 'escalations', 'count': 1},
        <String, Object?>{'kind': 'invitations', 'count': 0},
      ],
};

Map<String, Object?> announcementPage({bool empty = false}) =>
    <String, Object?>{
      'items': empty
          ? <Object?>[]
          : <Object?>[
              <String, Object?>{
                'id': '00000000-0000-4000-8000-0000000000f1',
                'title': 'Sample announcement',
                'body': 'Synthetic text of a clinic announcement.',
                'publishedAt': '2026-12-21T04:30:00.000Z',
                'expiresAt': null,
              },
            ],
      'nextCursor': null,
    };

/// `GET /clinic` with synthetic details (the real clinic's come from the reference seed).
Map<String, Object?> clinicBody({
  bool detailsConfirmed = false,
  bool supportConfirmed = false,
  List<Map<String, Object?>>? urgentHelp,
  bool noBranch = false,
  String? postalCode,
}) => <String, Object?>{
  'name': 'Sample Clinic',
  'website': 'https://clinic.example.com/',
  'consultationModes': <String>['in_person', 'online'],
  'languages': <String>['en', 'te', 'hi'],
  'detailsConfirmed': detailsConfirmed,
  'branches': noBranch
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'code': 'sample',
            'name': 'Sample branch',
            'addressLines': <String>['Sample Street 1', 'Sample Colony'],
            'city': 'Sample City',
            'state': 'Sample State',
            'postalCode': postalCode,
            'countryCode': 'IN',
            'phoneE164': '+15555550100',
            'email': 'clinic@example.com',
            'timezone': 'Asia/Kolkata',
            'hours': <Object?>[
              for (final weekday in <int>[1, 2, 3, 4, 5])
                <String, Object?>{
                  'weekday': weekday,
                  'opensAt': '09:00',
                  'closesAt': '18:00',
                },
              <String, Object?>{
                'weekday': 6,
                'opensAt': '09:00',
                'closesAt': '16:00',
              },
            ],
          },
        ],
  'services': <Object?>[],
  'support': <String, Object?>{
    'urgentHelp':
        urgentHelp ??
        <Map<String, Object?>>[
          <String, Object?>{
            'label': 'Sample urgent-help line',
            'phone': '5550100',
          },
        ],
    'messagingNotice': 'Messages are answered during clinic hours. This app is not monitored for emergencies.',
    'confirmed': supportConfirmed,
  },
};

const String parentDashboardPath = '/api/v1/parent/dashboard';
const String therapistDashboardPath = '/api/v1/therapist/dashboard';
const String adminDashboardPath = '/api/v1/admin/dashboard';
const String announcementsPath = '/api/v1/announcements';
const String clinicPath = '/api/v1/clinic';

/// An API that answers the M03 screens with the synthetic bodies above, for tests that show a
/// shell without caring about its data.
FakeApi sampleBackend() => FakeApi()
  ..on(
    'GET',
    parentDashboardPath,
    FakeResponse.json(200, parentDashboardBody()),
  )
  ..on(
    'GET',
    therapistDashboardPath,
    FakeResponse.json(200, therapistDashboardBody()),
  )
  ..on('GET', adminDashboardPath, FakeResponse.json(200, adminDashboardBody()))
  ..on('GET', announcementsPath, FakeResponse.json(200, announcementPage()))
  ..on('GET', clinicPath, FakeResponse.json(200, clinicBody()));
