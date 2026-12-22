import 'package:cimhans_care/app.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/auth/firebase_auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Run with a configuration file, for example
/// `flutter run --dart-define-from-file=config/dev.json` (see config/README.md).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fails at start-up with a clear message when the configuration file is missing or invalid.
  final config = AppConfig.fromEnvironment();
  final auth = await createAuthGateway(config);
  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        authGatewayProvider.overrideWithValue(auth),
      ],
      child: const CimhansCareApp(),
    ),
  );
}
