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

/// Build-time configuration. It holds no secrets: everything here is readable in the built app.
@immutable
final class AppConfig {
  const AppConfig({required this.environment, required this.apiBaseUrl});

  /// The values compiled in from `config/<environment>.json`, checked against the Android or
  /// iOS flavor the app was built with (web builds have none).
  factory AppConfig.fromEnvironment() => AppConfig.parse(
    environment: buildEnvironment,
    apiBaseUrl: const String.fromEnvironment('CIMHANS_API_BASE_URL'),
    flavor: appFlavor,
  );

  /// Validates raw values. Outside `dev` the API must use https. A [flavor], when given, must
  /// name the same environment, so that for example a `prod` app never talks to a `dev` API.
  factory AppConfig.parse({
    required String environment,
    required String apiBaseUrl,
    String? flavor,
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
    );
  }

  /// `CIMHANS_ENV` as compiled into this build: empty when no configuration file was given,
  /// as in `flutter test`.
  static const String buildEnvironment = String.fromEnvironment('CIMHANS_ENV');

  final AppEnvironment environment;

  /// Origin of the API, for example `https://api.example.org`.
  final Uri apiBaseUrl;

  bool get isDev => environment == AppEnvironment.dev;

  @override
  bool operator ==(Object other) =>
      other is AppConfig &&
      other.environment == environment &&
      other.apiBaseUrl == apiBaseUrl;

  @override
  int get hashCode => Object.hash(environment, apiBaseUrl);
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
