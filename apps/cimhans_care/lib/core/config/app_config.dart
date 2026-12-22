import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The three deployment environments. Each has a file `config/<name>.json` that every build,
/// run and test of the app on a device receives with `--dart-define-from-file`.
enum AppEnvironment { dev, staging, prod }

/// The app was built without a valid configuration file.
final class AppConfigException implements Exception {
  const AppConfigException(this.message);

  final String message;

  @override
  String toString() => 'AppConfigException: $message';
}

/// The Firebase project whose sign-in the app uses (decision D3). Firebase web configuration
/// values identify the project; they are not secrets.
@immutable
final class FirebaseConfig {
  const FirebaseConfig({
    required this.projectId,
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    this.authEmulatorHost,
  });

  final String projectId;
  final String apiKey;
  final String appId;
  final String messagingSenderId;

  /// `host:port` of the Firebase Auth emulator; only in `dev`, where it is required.
  final String? authEmulatorHost;

  @override
  bool operator ==(Object other) =>
      other is FirebaseConfig &&
      other.projectId == projectId &&
      other.apiKey == apiKey &&
      other.appId == appId &&
      other.messagingSenderId == messagingSenderId &&
      other.authEmulatorHost == authEmulatorHost;

  @override
  int get hashCode => Object.hash(
    projectId,
    apiKey,
    appId,
    messagingSenderId,
    authEmulatorHost,
  );
}

/// Build-time configuration. It holds no secrets: everything here is readable in the built app.
@immutable
final class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    this.firebase,
  });

  /// The values compiled in from `config/<environment>.json`, checked against the Android or
  /// iOS flavor the app was built with (web builds have none).
  factory AppConfig.fromEnvironment() => AppConfig.parse(
    environment: buildEnvironment,
    apiBaseUrl: const String.fromEnvironment('CIMHANS_API_BASE_URL'),
    flavor: appFlavor,
    firebaseProjectId: const String.fromEnvironment(
      'CIMHANS_FIREBASE_PROJECT_ID',
    ),
    firebaseApiKey: const String.fromEnvironment('CIMHANS_FIREBASE_API_KEY'),
    firebaseAppId: const String.fromEnvironment('CIMHANS_FIREBASE_APP_ID'),
    firebaseMessagingSenderId: const String.fromEnvironment(
      'CIMHANS_FIREBASE_MESSAGING_SENDER_ID',
    ),
    authEmulatorHost: const String.fromEnvironment(
      'CIMHANS_AUTH_EMULATOR_HOST',
    ),
  );

  /// Validates raw values. Outside `dev` the API must use https. A [flavor], when given, must
  /// name the same environment, so that for example a `prod` app never talks to a `dev` API.
  ///
  /// Firebase: all four project values or none (none = sign-in is not available in this build,
  /// as in `staging` and `prod` until CIMHANS has its Firebase projects). `dev` signs in only
  /// against the Auth emulator with a `demo-` project, which never exists at Firebase; the other
  /// environments never use the emulator or a `demo-` project.
  factory AppConfig.parse({
    required String environment,
    required String apiBaseUrl,
    String? flavor,
    String firebaseProjectId = '',
    String firebaseApiKey = '',
    String firebaseAppId = '',
    String firebaseMessagingSenderId = '',
    String authEmulatorHost = '',
  }) {
    final env = AppEnvironment.values.asNameMap()[environment];
    if (env == null) {
      throw const AppConfigException(
        'CIMHANS_ENV must be dev, staging or prod. '
        'Run or build with --dart-define-from-file=config/<environment>.json.',
      );
    }
    if (flavor != null && flavor.isNotEmpty && flavor != env.name) {
      throw const AppConfigException(
        'The build flavor and CIMHANS_ENV name different environments. Use '
        '--flavor <environment> with --dart-define-from-file=config/<environment>.json.',
      );
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.isAbsolute || uri.host.isEmpty) {
      throw const AppConfigException(
        'CIMHANS_API_BASE_URL must be an absolute http(s) URL.',
      );
    }
    final secure = uri.scheme == 'https';
    if (!secure && !(env == AppEnvironment.dev && uri.scheme == 'http')) {
      throw const AppConfigException(
        'CIMHANS_API_BASE_URL must use https outside dev.',
      );
    }
    if ((uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.userInfo.isNotEmpty) {
      throw const AppConfigException(
        'CIMHANS_API_BASE_URL must be the API origin only: the API paths include /api/v1.',
      );
    }
    return AppConfig(
      environment: env,
      apiBaseUrl: uri.replace(path: ''),
      firebase: _parseFirebase(
        env,
        projectId: firebaseProjectId,
        apiKey: firebaseApiKey,
        appId: firebaseAppId,
        messagingSenderId: firebaseMessagingSenderId,
        authEmulatorHost: authEmulatorHost,
      ),
    );
  }

  static final RegExp _projectIdPattern = RegExp(
    r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$',
  );
  static final RegExp _hostPortPattern = RegExp(r'^[A-Za-z0-9.-]+:[0-9]{1,5}$');

  static FirebaseConfig? _parseFirebase(
    AppEnvironment env, {
    required String projectId,
    required String apiKey,
    required String appId,
    required String messagingSenderId,
    required String authEmulatorHost,
  }) {
    final values = <String>[projectId, apiKey, appId, messagingSenderId];
    if (values.every((value) => value.isEmpty)) {
      if (authEmulatorHost.isNotEmpty) {
        throw const AppConfigException(
          'CIMHANS_AUTH_EMULATOR_HOST needs the CIMHANS_FIREBASE_* values.',
        );
      }
      return null;
    }
    if (values.any((value) => value.isEmpty)) {
      throw const AppConfigException(
        'Give all of CIMHANS_FIREBASE_PROJECT_ID, _API_KEY, _APP_ID and '
        '_MESSAGING_SENDER_ID, or none of them.',
      );
    }
    if (!_projectIdPattern.hasMatch(projectId)) {
      throw const AppConfigException(
        'CIMHANS_FIREBASE_PROJECT_ID must be a Firebase project id.',
      );
    }
    final demoProject = projectId.startsWith('demo-');
    if (env == AppEnvironment.dev) {
      if (!demoProject || authEmulatorHost.isEmpty) {
        throw const AppConfigException(
          'dev signs in only against the Firebase Auth emulator: use a demo- project id '
          'and CIMHANS_AUTH_EMULATOR_HOST.',
        );
      }
      if (!_hostPortPattern.hasMatch(authEmulatorHost)) {
        throw const AppConfigException(
          'CIMHANS_AUTH_EMULATOR_HOST must look like host:port.',
        );
      }
    } else if (demoProject || authEmulatorHost.isNotEmpty) {
      throw const AppConfigException(
        'staging and prod need a real Firebase project and never use the Auth emulator.',
      );
    }
    return FirebaseConfig(
      projectId: projectId,
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      authEmulatorHost: authEmulatorHost.isEmpty ? null : authEmulatorHost,
    );
  }

  /// `CIMHANS_ENV` as compiled into this build: empty when no configuration file was given,
  /// as in `flutter test`.
  static const String buildEnvironment = String.fromEnvironment('CIMHANS_ENV');

  final AppEnvironment environment;

  /// Origin of the API, for example `https://api.example.org`.
  final Uri apiBaseUrl;

  /// The Firebase project for sign-in, or null when this build cannot sign in (yet).
  final FirebaseConfig? firebase;

  bool get isDev => environment == AppEnvironment.dev;

  @override
  bool operator ==(Object other) =>
      other is AppConfig &&
      other.environment == environment &&
      other.apiBaseUrl == apiBaseUrl &&
      other.firebase == firebase;

  @override
  int get hashCode => Object.hash(environment, apiBaseUrl, firebase);
}

/// Whether the developer tools (design gallery, diagnostics) are compiled in at all.
///
/// A compile-time constant: in `staging` and `prod` builds it is false, so their routes are never
/// registered and the compiler removes their code. Tests run without a configuration file and
/// decide with the [AppConfig] they pass in.
const bool kDevToolsCompiledIn =
    AppConfig.buildEnvironment == '' || AppConfig.buildEnvironment == 'dev';

/// The configuration of the running app. Overridden in `main()` and in tests.
final appConfigProvider = Provider<AppConfig>(
  (ref) =>
      throw StateError('appConfigProvider must be overridden (see main.dart).'),
);
