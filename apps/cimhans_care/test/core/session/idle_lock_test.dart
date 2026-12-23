import 'package:cimhans_care/app.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/session/idle_lock.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_auth_gateway.dart';
import '../../helpers/test_app.dart';

// The idle lock of staff web sessions (AUTH-11, criterion D6). The clock is the test's: it
// moves only when the test moves it.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

/// Stands in for the input events the web build hears on the page itself: a screen reader's
/// clicks on the accessibility tree, typing on a phone's on-screen keyboard.
class FakePageActivity {
  void Function()? _onActivity;
  int listening = 0;

  void Function() listen(void Function() onActivity) {
    _onActivity = onActivity;
    listening++;
    return () {
      listening--;
      _onActivity = null;
    };
  }

  void happens() => _onActivity?.call();
}

void main() {
  late DateTime now;
  late FakeAuthGateway auth;

  setUp(() {
    now = sampleNow;
    auth = FakeAuthGateway();
  });
  tearDown(() => auth.close());

  /// Lets [duration] pass on the clock and gives the lock's timer the chance to look.
  Future<void> wait(WidgetTester tester, Duration duration) async {
    now = now.add(duration);
    await tester.pump(idleLockCheckInterval);
    await tester.pumpAndSettle();
  }

  /// The whole app, signed in as [accountType]; its router follows the session.
  Future<GoRouter> open(
    WidgetTester tester, {
    AccountType accountType = AccountType.therapist,
    int? minutes = 30,
    bool web = true,
    FakePageActivity? page,
  }) async {
    setWindowSize(tester, const Size(1024, 900));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...fakeBackendOverrides(auth, sampleBackend()),
          sessionProvider.overrideWithBuild(
            (ref, notifier) => SignedIn(
              accountType: accountType,
              fullName: 'Sample Staff Member',
              idleLockMinutes: minutes,
            ),
          ),
          clockProvider.overrideWithValue(() => now),
          idleLockOnThisPlatformProvider.overrideWithValue(web),
          if (page != null) pageActivityProvider.overrideWithValue(page.listen),
        ],
        child: const CimhansCareApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(
      tester.element(find.byType(CimhansCareApp)),
    ).read(routerProvider);
    expect(currentLocation(router), AppPaths.homeOf(accountType));
    return router;
  }

  testWidgets('signs out after the configured time without activity', (
    tester,
  ) async {
    final router = await open(tester);
    await wait(tester, const Duration(minutes: 29));
    expect(currentLocation(router), AppPaths.therapistHome);
    expect(auth.calls, isNot(contains('signOut')));

    await wait(tester, const Duration(minutes: 1));
    expect(auth.calls, contains('signOut'));
    expect(currentLocation(router), AppPaths.signIn);
    expect(
      find.text(
        'You were signed out after 30 minutes without activity. Please sign in again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('pointer activity starts the time again', (tester) async {
    final router = await open(tester);
    await wait(tester, const Duration(minutes: 20));
    await tester.tapAt(const Offset(600, 450));
    await wait(tester, const Duration(minutes: 20));
    expect(currentLocation(router), AppPaths.therapistHome);
    await wait(tester, const Duration(minutes: 10));
    expect(currentLocation(router), AppPaths.signIn);
  });

  testWidgets('keys count as activity too', (tester) async {
    final router = await open(tester);
    await wait(tester, const Duration(minutes: 25));
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await wait(tester, const Duration(minutes: 25));
    expect(currentLocation(router), AppPaths.therapistHome);
  });

  testWidgets(
    'input only the page hears (a screen reader\'s click) counts too',
    (tester) async {
      final page = FakePageActivity();
      final router = await open(tester, page: page);
      expect(page.listening, 1);
      await wait(tester, const Duration(minutes: 20));
      page.happens();
      await wait(tester, const Duration(minutes: 20));
      expect(currentLocation(router), AppPaths.therapistHome);
      await wait(tester, const Duration(minutes: 10));
      expect(currentLocation(router), AppPaths.signIn);
      // Signed out: the page is no longer listened to.
      expect(page.listening, 0);
    },
  );

  testWidgets('a hidden tab is checked as soon as it is shown again', (
    tester,
  ) async {
    final router = await open(tester);
    // The browser ran no timers meanwhile: only the clock moved.
    now = now.add(const Duration(hours: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(currentLocation(router), AppPaths.signIn);
  });

  testWidgets('the admin shell locks as well', (tester) async {
    final router = await open(
      tester,
      accountType: AccountType.admin,
      minutes: 5,
    );
    await wait(tester, const Duration(minutes: 5));
    expect(currentLocation(router), AppPaths.signIn);
    expect(
      find.text(
        'You were signed out after 5 minutes without activity. Please sign in again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('parents are not signed out (no idle time for them)', (
    tester,
  ) async {
    final page = FakePageActivity();
    final router = await open(
      tester,
      accountType: AccountType.parent,
      minutes: null,
      page: page,
    );
    await wait(tester, const Duration(hours: 3));
    expect(currentLocation(router), AppPaths.parentHome);
    expect(auth.calls, isNot(contains('signOut')));
    expect(page.listening, 0);
  });

  testWidgets('only on the web: the phone apps use the device lock', (
    tester,
  ) async {
    final page = FakePageActivity();
    final router = await open(tester, web: false, page: page);
    await wait(tester, const Duration(hours: 3));
    expect(currentLocation(router), AppPaths.therapistHome);
    expect(page.listening, 0);
  });
}
