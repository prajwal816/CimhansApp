import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/branding/brand_assets.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_api.dart';

/// Configurations used by the tests. Synthetic values only.
final AppConfig devConfig = AppConfig.parse(
  environment: 'dev',
  apiBaseUrl: 'http://localhost:3000',
);
final AppConfig stagingConfig = AppConfig.parse(
  environment: 'staging',
  apiBaseUrl: 'https://api.staging.example.invalid',
);
final AppConfig prodConfig = AppConfig.parse(
  environment: 'prod',
  apiBaseUrl: 'https://api.example.invalid',
);

/// Sets the test window to [size] logical pixels at a device pixel ratio of 1.
void setWindowSize(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

List<Override> _baseOverrides(
  AppConfig config,
  Session session, {
  bool brandAssetsAvailable = false,
  AuthGateway? auth,
  FakeApi? api,
  DateTime Function()? clock,
}) {
  return <Override>[
    appConfigProvider.overrideWithValue(config),
    sessionProvider.overrideWithBuild((ref, notifier) => session),
    // No official logo in the repository yet (decision D1): by default the text placeholder is
    // shown, as in the real app.
    brandAssetsAvailableProvider.overrideWithValue(
      AsyncData<bool>(brandAssetsAvailable),
    ),
    // A fixed "now", so that dates on screen (and golden images) do not change.
    clockProvider.overrideWithValue(clock ?? () => sampleNow),
    // The app's identity provider stays "unavailable" unless the test brings one.
    if (auth != null) authGatewayProvider.overrideWithValue(auth),
    // Nothing goes to the network: by default the first screens get synthetic data.
    apiOverride(api ?? sampleBackend(), config: config),
  ];
}

Widget _withTextScale(BuildContext context, Widget? child, double textScale) =>
    MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    );

/// Pumps [child] inside the app's theme and localisations, without the router.
Future<void> pumpThemed(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  AppConfig? config,
  Session session = const SignedOut(),
  bool brandAssetsAvailable = false,
  AuthGateway? auth,
  FakeApi? api,
  DateTime Function()? clock,
  List<Override> overrides = const <Override>[],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ..._baseOverrides(
          config ?? devConfig,
          session,
          brandAssetsAvailable: brandAssetsAvailable,
          auth: auth,
          api: api,
          clock: clock,
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: CimhansTheme.light,
        darkTheme: CimhansTheme.dark,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => _withTextScale(context, child, textScale),
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Pumps the real router at [location] for [session] and returns it.
///
/// [overrides] come after the base ones (configuration, fixed session and clock, no logo, the
/// identity provider [auth] and the API [api]; by default a fake identity provider and
/// [sampleBackend]). Without [settle], only the first frames are pumped: for screens with a
/// progress indicator that never stops.
Future<GoRouter> pumpRouterApp(
  WidgetTester tester, {
  required Session session,
  required String location,
  AppConfig? config,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  AuthGateway? auth,
  FakeApi? api,
  DateTime Function()? clock,
  List<Override> overrides = const <Override>[],
  bool settle = true,
}) async {
  final router = createRouter(
    config: config ?? devConfig,
    session: () => session,
    initialLocation: location,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ..._baseOverrides(
          config ?? devConfig,
          session,
          auth: auth,
          api: api,
          clock: clock,
        ),
        ...overrides,
      ],
      child: MaterialApp.router(
        theme: CimhansTheme.light,
        darkTheme: CimhansTheme.dark,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => _withTextScale(context, child, textScale),
        routerConfig: router,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return router;
}

/// The location the router currently shows.
String currentLocation(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;
