import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Android network rules that a phone on USB relies on (`config/README.md`): it reaches the
/// computer's API and Auth emulator at `localhost` and `127.0.0.1` through `adb reverse`, so
/// nothing has to be opened on the network or allowed beyond these addresses. These tests keep
/// plain HTTP limited to the `dev` flavor and to this computer.
void main() {
  const devRules = 'android/app/src/dev/res/xml/network_security_config.xml';
  const thisComputer = <String>{'localhost', '127.0.0.1', '10.0.2.2'};

  final manifests = Directory('android/app/src')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('AndroidManifest.xml'))
      .toList();

  test('there are manifests to check', () {
    expect(
      manifests.map(_path),
      contains('android/app/src/main/AndroidManifest.xml'),
    );
  });

  test(
    'only the dev flavor has network rules; staging and prod keep HTTPS only',
    () {
      final ruleFiles = Directory('android/app/src')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.xml'))
          .where(
            (file) =>
                file.readAsStringSync().contains('<network-security-config'),
          )
          .map(_path)
          .toList();
      expect(ruleFiles, <String>[devRules]);
      final referencing = <String>[
        for (final manifest in manifests)
          if (_withoutComments(manifest.readAsStringSync())
              .contains('networkSecurityConfig'))
            _path(manifest),
      ];
      expect(referencing, <String>['android/app/src/dev/AndroidManifest.xml']);
    },
  );

  test('no manifest allows plain HTTP to every server', () {
    final offences = <String>[
      for (final manifest in manifests)
        if (_withoutComments(manifest.readAsStringSync())
            .contains('usesCleartextTraffic'))
          _path(manifest),
    ];
    expect(offences, isEmpty);
  });

  test('dev allows plain HTTP only to this computer, without subdomains', () {
    final rules = _withoutComments(File(devRules).readAsStringSync());
    expect(
      RegExp(r'<base-config\s+cleartextTrafficPermitted="false"\s*/>')
          .hasMatch(rules),
      isTrue,
      reason: 'everything else needs HTTPS',
    );
    final domainConfigs = RegExp(
      r'<domain-config\s+cleartextTrafficPermitted="true"\s*>(.*?)</domain-config>',
      dotAll: true,
    ).allMatches(rules).toList();
    expect(domainConfigs, hasLength(1));
    final domains = RegExp(
      r'<domain\s+includeSubdomains="(true|false)"\s*>([^<]*)</domain>',
    ).allMatches(domainConfigs.single.group(1)!).toList();
    expect(
      domains.map((domain) => domain.group(2)!.trim()).toSet(),
      thisComputer,
    );
    expect(domains, hasLength(thisComputer.length));
    expect(domains.map((domain) => domain.group(1)).toSet(), <String>{'false'});
  });

  test(
    "dev.json's API and Auth emulator are on this computer, which dev allows",
    () {
      final dev = jsonDecode(
        File('config/dev.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final api = Uri.parse(dev['CIMHANS_API_BASE_URL'] as String);
      final emulator = dev['CIMHANS_AUTH_EMULATOR_HOST'] as String;
      expect(thisComputer, contains(api.host));
      expect(
        thisComputer,
        contains(emulator.substring(0, emulator.lastIndexOf(':'))),
      );
    },
  );

  test(
    'no configuration or network rule names an address on a private network',
    () {
      // A phone on USB needs none (adb reverse); a LAN address would also differ on every machine.
      final privateAddress = RegExp(
        r'\b(10\.(?!0\.2\.2\b)\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|'
        r'172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}|169\.254\.\d{1,3}\.\d{1,3})\b',
      );
      final files = <File>[
        ...Directory('config').listSync().whereType<File>(),
        File(devRules),
        ...manifests,
      ];
      final offences = <String>[
        for (final file in files)
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (privateAddress.hasMatch(line)) '${_path(file)}:${index + 1}',
      ];
      expect(offences, isEmpty);
    },
  );
}

String _path(File file) => file.path.replaceAll(r'\', '/');

String _withoutComments(String xml) =>
    xml.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
