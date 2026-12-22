import 'dart:convert';
import 'dart:io';

import 'package:cimhans_care/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig.parse', () {
    test('accepts http://localhost in dev and keeps only the origin', () {
      final config = AppConfig.parse(
        environment: 'dev',
        apiBaseUrl: 'http://localhost:3000/',
      );
      expect(config.environment, AppEnvironment.dev);
      expect(config.isDev, isTrue);
      expect(config.apiBaseUrl.toString(), 'http://localhost:3000');
    });

    test('accepts https in staging and prod', () {
      for (final environment in <String>['staging', 'prod']) {
        final config = AppConfig.parse(
          environment: environment,
          apiBaseUrl: 'https://api.example.invalid',
        );
        expect(config.environment.name, environment);
        expect(config.isDev, isFalse);
      }
    });

    test('refuses a missing or unknown environment', () {
      for (final environment in <String>['', 'production', 'DEV']) {
        expect(
          () => AppConfig.parse(
            environment: environment,
            apiBaseUrl: 'https://api.example.invalid',
          ),
          throwsA(isA<AppConfigException>()),
        );
      }
    });

    test('refuses plain http outside dev', () {
      for (final environment in <String>['staging', 'prod']) {
        expect(
          () => AppConfig.parse(
            environment: environment,
            apiBaseUrl: 'http://api.example.invalid',
          ),
          throwsA(isA<AppConfigException>()),
        );
      }
    });

    test('refuses relative URLs, paths, queries and credentials', () {
      for (final url in <String>[
        '',
        'api.example.invalid',
        'https://api.example.invalid/api/v1',
        'https://api.example.invalid?x=1',
        'https://user:secret@api.example.invalid',
        'ftp://api.example.invalid',
      ]) {
        expect(
          () => AppConfig.parse(environment: 'prod', apiBaseUrl: url),
          throwsA(isA<AppConfigException>()),
          reason: url,
        );
      }
    });

    test('accepts a build flavor that names the same environment, or none', () {
      for (final environment in AppEnvironment.values) {
        for (final flavor in <String?>[environment.name, null, '']) {
          expect(
            AppConfig.parse(
              environment: environment.name,
              apiBaseUrl: 'https://api.example.invalid',
              flavor: flavor,
            ).environment,
            environment,
            reason: 'flavor $flavor',
          );
        }
      }
    });

    test('refuses a build flavor that names another environment', () {
      for (final (environment, flavor) in <(String, String)>[
        ('dev', 'prod'),
        ('prod', 'dev'),
        ('staging', 'prod'),
        ('prod', 'Prod'),
      ]) {
        expect(
          () => AppConfig.parse(
            environment: environment,
            apiBaseUrl: 'https://api.example.invalid',
            flavor: flavor,
          ),
          throwsA(isA<AppConfigException>()),
          reason: '$environment with flavor $flavor',
        );
      }
    });

    test('the exception message never contains the submitted value', () {
      try {
        AppConfig.parse(
          environment: 'prod',
          apiBaseUrl: 'https://user:secret@api.example.invalid',
        );
        fail('expected an AppConfigException');
      } on AppConfigException catch (error) {
        expect(error.toString(), isNot(contains('secret')));
      }
    });
  });

  test('flutter test runs without a configuration file, so developer tools '
      'are compiled in and the AppConfig decides', () {
    expect(AppConfig.buildEnvironment, isEmpty);
    expect(kDevToolsCompiledIn, isTrue);
  });

  group('Firebase settings', () {
    // The values of config/dev.json: a demo- project exists only in the emulator.
    const projectId = 'demo-cimhans-care';
    const apiKey = 'demo-api-key';
    const appId = '1:000000000000:web:0000000000000000000000';
    const senderId = '000000000000';
    const emulator = '127.0.0.1:9099';

    AppConfig parse(
      String environment, {
      String firebaseProjectId = projectId,
      String firebaseApiKey = apiKey,
      String firebaseAppId = appId,
      String firebaseMessagingSenderId = senderId,
      String authEmulatorHost = emulator,
    }) => AppConfig.parse(
      environment: environment,
      apiBaseUrl: environment == 'dev'
          ? 'http://localhost:3000'
          : 'https://api.example.invalid',
      firebaseProjectId: firebaseProjectId,
      firebaseApiKey: firebaseApiKey,
      firebaseAppId: firebaseAppId,
      firebaseMessagingSenderId: firebaseMessagingSenderId,
      authEmulatorHost: authEmulatorHost,
    );

    AppConfig parseWithout(String environment) => parse(
      environment,
      firebaseProjectId: '',
      firebaseApiKey: '',
      firebaseAppId: '',
      firebaseMessagingSenderId: '',
      authEmulatorHost: '',
    );

    test('without any Firebase value the build has no sign-in', () {
      for (final environment in AppEnvironment.values) {
        expect(parseWithout(environment.name).firebase, isNull);
      }
    });

    test('dev signs in against the emulator with a demo- project', () {
      final firebase = parse('dev').firebase!;
      expect(firebase.projectId, projectId);
      expect(firebase.apiKey, apiKey);
      expect(firebase.appId, appId);
      expect(firebase.messagingSenderId, senderId);
      expect(firebase.authEmulatorHost, emulator);
      expect(parse('dev'), parse('dev'));
      expect(parse('dev'), isNot(parseWithout('dev')));
    });

    test('dev refuses a real project and a missing or malformed emulator', () {
      for (final (project, host) in <(String, String)>[
        ('cimhans-care-dev', emulator),
        (projectId, ''),
        (projectId, '127.0.0.1'),
        (projectId, 'http://127.0.0.1:9099'),
        (projectId, '127.0.0.1:port'),
      ]) {
        expect(
          () =>
              parse('dev', firebaseProjectId: project, authEmulatorHost: host),
          throwsA(isA<AppConfigException>()),
          reason: '$project with "$host"',
        );
      }
    });

    test('staging and prod take a real project, without the emulator', () {
      for (final environment in <String>['staging', 'prod']) {
        final firebase = parse(
          environment,
          firebaseProjectId: 'cimhans-care-$environment',
          authEmulatorHost: '',
        ).firebase!;
        expect(firebase.projectId, 'cimhans-care-$environment');
        expect(firebase.authEmulatorHost, isNull);
        for (final (project, host) in <(String, String)>[
          ('cimhans-care-$environment', emulator),
          (projectId, ''),
        ]) {
          expect(
            () => parse(
              environment,
              firebaseProjectId: project,
              authEmulatorHost: host,
            ),
            throwsA(isA<AppConfigException>()),
            reason: '$environment: $project with "$host"',
          );
        }
      }
    });

    test('refuses some project values without the others', () {
      final partial = <AppConfig Function()>[
        () => parse('dev', firebaseProjectId: ''),
        () => parse('dev', firebaseApiKey: ''),
        () => parse('dev', firebaseAppId: ''),
        () => parse('dev', firebaseMessagingSenderId: ''),
        () => AppConfig.parse(
          environment: 'dev',
          apiBaseUrl: 'http://localhost:3000',
          authEmulatorHost: emulator,
        ),
      ];
      for (final (index, attempt) in partial.indexed) {
        expect(
          attempt,
          throwsA(isA<AppConfigException>()),
          reason: 'case $index',
        );
      }
    });

    test('refuses a malformed project id', () {
      for (final project in <String>[
        'Demo-Cimhans',
        'demo_cimhans',
        'demo',
        'demo-cimhans-',
        'demo-${'x' * 30}',
      ]) {
        expect(
          () => parse('dev', firebaseProjectId: project),
          throwsA(isA<AppConfigException>()),
          reason: project,
        );
      }
    });

    test('the exception message never contains the submitted values', () {
      try {
        parse('prod', firebaseApiKey: 'value-that-must-not-appear');
        fail('expected an AppConfigException');
      } on AppConfigException catch (error) {
        expect(error.toString(), isNot(contains('value-that-must-not-appear')));
        expect(error.toString(), isNot(contains(projectId)));
      }
    });
  });

  group('config/*.json', () {
    Map<String, String> valuesOf(String name) => (json.decode(
      File('config/$name.json').readAsStringSync(),
    ) as Map<String, Object?>).cast<String, String>();

    AppConfig parseFile(Map<String, String> values) => AppConfig.parse(
      environment: values['CIMHANS_ENV']!,
      apiBaseUrl: values['CIMHANS_API_BASE_URL']!,
      firebaseProjectId: values['CIMHANS_FIREBASE_PROJECT_ID'] ?? '',
      firebaseApiKey: values['CIMHANS_FIREBASE_API_KEY'] ?? '',
      firebaseAppId: values['CIMHANS_FIREBASE_APP_ID'] ?? '',
      firebaseMessagingSenderId:
          values['CIMHANS_FIREBASE_MESSAGING_SENDER_ID'] ?? '',
      authEmulatorHost: values['CIMHANS_AUTH_EMULATOR_HOST'] ?? '',
    );

    for (final environment in AppEnvironment.values) {
      test(
        '${environment.name}.json is valid and holds only the known keys',
        () {
          final values = valuesOf(environment.name);
          expect(values.keys.toSet(), <String>{
            'CIMHANS_ENV',
            'CIMHANS_API_BASE_URL',
            'CIMHANS_FIREBASE_PROJECT_ID',
            'CIMHANS_FIREBASE_API_KEY',
            'CIMHANS_FIREBASE_APP_ID',
            'CIMHANS_FIREBASE_MESSAGING_SENDER_ID',
            // The emulator is for dev only; the other files have no such key at all.
            if (environment == AppEnvironment.dev) 'CIMHANS_AUTH_EMULATOR_HOST',
          });
          expect(parseFile(values).environment, environment);
        },
      );
    }

    test('dev signs in only against the local Auth emulator', () {
      final firebase = parseFile(valuesOf('dev')).firebase!;
      expect(firebase.projectId, startsWith('demo-'));
      expect(firebase.authEmulatorHost, '127.0.0.1:9099');
    });

    test(
      'staging and prod do not point at a real server or Firebase project yet '
      '(decisions D2 and D3)',
      () {
        for (final name in <String>['staging', 'prod']) {
          final values = valuesOf(name);
          expect(
            Uri.parse(values['CIMHANS_API_BASE_URL']!).host,
            endsWith('.invalid'),
          );
          expect(parseFile(values).firebase, isNull, reason: name);
        }
      },
    );
  });
}
