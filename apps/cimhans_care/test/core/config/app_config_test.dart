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

  group('config/*.json', () {
    for (final environment in AppEnvironment.values) {
      test(
        '${environment.name}.json is valid and holds only the known keys',
        () {
          final file = File('config/${environment.name}.json');
          final values = (json.decode(
            file.readAsStringSync(),
          ) as Map<String, Object?>).cast<String, String>();
          expect(values.keys.toSet(), <String>{
            'CIMHANS_ENV',
            'CIMHANS_API_BASE_URL',
          });
          final config = AppConfig.parse(
            environment: values['CIMHANS_ENV']!,
            apiBaseUrl: values['CIMHANS_API_BASE_URL']!,
          );
          expect(config.environment, environment);
        },
      );
    }

    test(
      'staging and prod do not point at a real server yet (decision D2)',
      () {
        for (final name in <String>['staging', 'prod']) {
          final values = json.decode(
            File('config/$name.json').readAsStringSync(),
          ) as Map<String, Object?>;
          expect(
            Uri.parse(values['CIMHANS_API_BASE_URL']! as String).host,
            endsWith('.invalid'),
          );
        }
      },
    );
  });
}
