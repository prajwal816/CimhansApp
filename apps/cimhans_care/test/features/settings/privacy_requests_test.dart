import 'dart:async';

import 'package:cimhans_care/app.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_auth_gateway.dart';
import '../../helpers/test_app.dart';

// Privacy requests in Settings (AUTH-13), driven as a person would, against the fake identity
// provider and the fake API. Synthetic people and texts only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _me = '/api/v1/me';
const String _requests = '/api/v1/me/privacy-requests';
const String _privacy = 'privacy.submit_own';
final String _reference = l10n.privacyRequestReference(
  reference: '00000000-0000-4000-8000-0000000000e3',
);

const AuthAccount _verified = AuthAccount(
  uid: 'synthetic-uid',
  email: 'sample.parent@example.com',
  emailVerified: true,
);

final class _App {
  _App(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  String get location => currentLocation(container.read(routerProvider));

  Future<void> go(String location) async {
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder finder, {bool settle = true}) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tapFilled(String label, {bool settle = true}) =>
      tap(find.widgetWithText(FilledButton, label), settle: settle);

  Future<void> tapOutlined(String label) =>
      tap(find.widgetWithText(OutlinedButton, label));

  /// Chooses a kind of request by tapping its title.
  Future<void> choose(String kindLabel) => tap(find.text(kindLabel));

  Future<void> enterDetails(String text) async {
    final field = find.widgetWithText(
      TextField,
      l10n.privacyRequestDetailsLabel,
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pump();
  }
}

void main() {
  late FakeApi backend;
  late FakeAuthGateway auth;

  setUp(() {
    backend = FakeApi();
    auth = FakeAuthGateway();
  });

  tearDown(() => auth.close());

  /// Signs in an account of [accountType] and opens [location].
  Future<_App> start(
    WidgetTester tester, {
    String accountType = 'parent',
    List<String> permissions = const <String>[_privacy],
    String? location,
    Size size = const Size(400, 900),
  }) async {
    backend.on(
      'GET',
      _me,
      FakeResponse.json(
        200,
        meBody(accountType: accountType, permissions: permissions),
      ),
    );
    auth.emit(_verified);
    setWindowSize(tester, size);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeBackendOverrides(auth, backend),
        child: const CimhansCareApp(),
      ),
    );
    await tester.pumpAndSettle();
    final app = _App(
      tester,
      ProviderScope.containerOf(tester.element(find.byType(CimhansCareApp))),
    );
    await app.go(location ?? '/$accountType/more/settings/privacy-requests');
    return app;
  }

  /// Stands in for the device clipboard: records what is copied, or refuses as a browser may.
  List<Object?> clipboard(WidgetTester tester, {bool refuse = false}) {
    final copied = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        if (refuse) throw PlatformException(code: 'copy_fail');
        copied.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return copied;
  }

  void history(List<Map<String, Object?>> items, {String? nextCursor}) =>
      backend.on(
        'GET',
        _requests,
        FakeResponse.json(
          200,
          privacyRequestPage(items, nextCursor: nextCursor),
        ),
      );

  group('Settings', () {
    testWidgets('lead to the privacy requests', (tester) async {
      history(const <Map<String, Object?>>[]);
      final app = await start(tester, location: '/parent/more/settings');
      expect(find.text(l10n.settingsPrivacyHeading), findsOneWidget);
      await app.tapOutlined(l10n.settingsPrivacyRequests);
      expect(app.location, '/parent/more/settings/privacy-requests');
      expect(find.text(l10n.privacyRequestsTitle), findsWidgets);
    });

    testWidgets('show no privacy section without the permission', (
      tester,
    ) async {
      final app = await start(
        tester,
        permissions: const <String>['profile.manage_own'],
        location: '/parent/more/settings',
      );
      expect(find.text(l10n.settingsPrivacyHeading), findsNothing);
      // The address itself leads back to Settings; the API would refuse anyway.
      await app.go('/parent/more/settings/privacy-requests');
      expect(app.location, '/parent/more/settings');
      expect(backend.requestsTo('GET', _requests), isEmpty);
    });

    for (final accountType in <String>['therapist', 'admin']) {
      testWidgets('$accountType accounts have privacy requests too', (
        tester,
      ) async {
        history(<Map<String, Object?>>[samplePrivacyRequests.first]);
        final app = await start(tester, accountType: accountType);
        expect(app.location, '/$accountType/more/settings/privacy-requests');
        expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
      });
    }
  });

  group('the list', () {
    testWidgets(
      'shows each request: kind, status, dates in Asia/Kolkata, text, reference',
      (tester) async {
        history(samplePrivacyRequests);
        await start(tester);
        final request = backend.requestsTo('GET', _requests).single;
        // Own requests only: the API takes no user id, just the signed-in token.
        expect(request.query, <String, String>{'limit': '20'});
        expect(request.authorization, 'Bearer ${FakeAuthGateway.token}');

        expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
        expect(find.text(l10n.privacyKindAccess), findsOneWidget);
        expect(find.text(l10n.privacyKindGrievance), findsOneWidget);
        expect(find.text(l10n.privacyStatusSubmitted), findsOneWidget);
        expect(find.text(l10n.privacyStatusInReview), findsOneWidget);
        expect(find.text(l10n.privacyStatusCompleted), findsOneWidget);
        // 11:00 UTC is 4:30 PM in Kolkata; 04:15 UTC is 9:45 AM.
        expect(
          find.text(l10n.privacyRequestSentAt(date: '22 Dec 2026, 4:30 PM')),
          findsOneWidget,
        );
        expect(
          find.text(l10n.privacyRequestSentAt(date: '15 Dec 2026, 9:45 AM')),
          findsOneWidget,
        );
        expect(
          find.text(l10n.privacyRequestClosedAt(date: '2 Dec 2026, 12:00 PM')),
          findsOneWidget,
        );
        expect(
          find.text('Synthetic: the spelling of my name is wrong.'),
          findsOneWidget,
        );
        expect(
          find.text(
            l10n.privacyRequestReference(
              reference: '00000000-0000-4000-8000-0000000000e3',
            ),
          ),
          findsOneWidget,
        );
        // No response time is promised: the placeholder says so, marked as not legal text.
        expect(
          find.text(l10n.privacyRequestsHandlingPlaceholder),
          findsOneWidget,
        );
        expect(
          l10n.privacyRequestsHandlingPlaceholder,
          startsWith('NOT LEGAL'),
        );
      },
    );

    testWidgets('screen readers get each line of a request, as text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      history(<Map<String, Object?>>[samplePrivacyRequests.first]);
      await start(tester);
      // Each line on its own, the reference too: merged into the card, a selectable reference made
      // the card a text field, which the web exposes without the reference in it.
      for (final line in <String>[
        l10n.privacyKindCorrection,
        l10n.privacyStatusSubmitted,
        l10n.privacyRequestSentAt(date: '22 Dec 2026, 4:30 PM'),
        'Synthetic: the spelling of my name is wrong.',
        _reference,
      ]) {
        expect(
          tester.getSemantics(find.text(line)),
          isSemantics(label: line, isTextField: false),
          reason: line,
        );
      }
      semantics.dispose();
    });

    testWidgets('the reference can be copied, and the app says so', (
      tester,
    ) async {
      final copied = clipboard(tester);
      history(<Map<String, Object?>>[samplePrivacyRequests.first]);
      final app = await start(tester);
      await app.tap(
        find.widgetWithText(TextButton, l10n.privacyRequestCopyReference),
      );
      expect(copied, <Object?>[
        <String, Object?>{'text': '00000000-0000-4000-8000-0000000000e3'},
      ]);
      expect(find.text(l10n.privacyRequestReferenceCopied), findsOneWidget);
    });

    testWidgets('a copy the device refuses is not reported as done', (
      tester,
    ) async {
      clipboard(tester, refuse: true);
      history(<Map<String, Object?>>[samplePrivacyRequests.first]);
      final app = await start(tester);
      await app.tap(
        find.widgetWithText(TextButton, l10n.privacyRequestCopyReference),
      );
      expect(find.text(l10n.privacyRequestReferenceNotCopied), findsOneWidget);
      expect(find.text(l10n.privacyRequestReferenceCopied), findsNothing);
      expect(find.text(_reference), findsOneWidget);
    });

    testWidgets('kinds the form does not offer are still listed', (
      tester,
    ) async {
      history(<Map<String, Object?>>[
        privacyRequestBody(
          '00000000-0000-4000-8000-0000000000f1',
          kind: 'erasure',
        ),
        privacyRequestBody(
          '00000000-0000-4000-8000-0000000000f2',
          kind: 'nomination',
          status: 'withdrawn',
        ),
      ]);
      await start(tester);
      expect(find.text(l10n.privacyKindErasure), findsOneWidget);
      expect(find.text(l10n.privacyKindNomination), findsOneWidget);
      expect(find.text(l10n.privacyStatusWithdrawn), findsOneWidget);
    });

    testWidgets('says when there are no requests yet', (tester) async {
      history(const <Map<String, Object?>>[]);
      await start(tester);
      expect(find.text(l10n.privacyRequestsEmpty), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, l10n.privacyRequestsNew),
        findsOneWidget,
      );
    });

    testWidgets('an error offers to try again, with the reference', (
      tester,
    ) async {
      backend
        ..on('GET', _requests, FakeResponse.problem(503, 'service_unavailable'))
        ..on(
          'GET',
          _requests,
          FakeResponse.json(200, privacyRequestPage(samplePrivacyRequests)),
        );
      final app = await start(tester);
      expect(find.text(l10n.problemUnavailable), findsOneWidget);
      expect(
        find.text(l10n.errorReference(requestId: 'synthetic-request-id')),
        findsOneWidget,
      );
      await app.tapFilled(l10n.actionRetry);
      expect(find.text(l10n.problemUnavailable), findsNothing);
      expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
      expect(backend.requestsTo('GET', _requests), hasLength(2));
    });

    testWidgets('loads earlier requests page by page', (tester) async {
      backend
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(
              samplePrivacyRequests.sublist(0, 2),
              nextCursor: 'synthetic-cursor',
            ),
          ),
        )
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(samplePrivacyRequests.sublist(2)),
          ),
        );
      final app = await start(tester);
      expect(find.text(l10n.privacyKindGrievance), findsNothing);
      await app.tapOutlined(l10n.privacyRequestsLoadMore);
      expect(backend.requestsTo('GET', _requests).last.query, <String, String>{
        'limit': '20',
        'cursor': 'synthetic-cursor',
      });
      expect(find.text(l10n.privacyKindGrievance), findsOneWidget);
      expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, l10n.privacyRequestsLoadMore),
        findsNothing,
      );
    });

    testWidgets('a failed page keeps what is shown and can be asked again', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(
              samplePrivacyRequests.sublist(0, 1),
              nextCursor: 'synthetic-cursor',
            ),
          ),
        )
        ..on('GET', _requests, const FakeResponse.network())
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(samplePrivacyRequests.sublist(1)),
          ),
        );
      final app = await start(tester);
      await app.tapOutlined(l10n.privacyRequestsLoadMore);
      expect(find.text(l10n.problemNetwork), findsOneWidget);
      expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
      await app.tapOutlined(l10n.privacyRequestsLoadMore);
      expect(find.text(l10n.problemNetwork), findsNothing);
      expect(find.text(l10n.privacyKindGrievance), findsOneWidget);
    });

    testWidgets('a sign-in that ended meanwhile leads to sign-in', (
      tester,
    ) async {
      backend.on(
        'GET',
        _requests,
        FakeResponse.problem(401, 'authentication_required'),
      );
      final app = await start(tester, location: '/parent/more/settings');
      backend.only(
        'GET',
        _me,
        FakeResponse.problem(401, 'authentication_required'),
      );
      await app.go('/parent/more/settings/privacy-requests');
      expect(app.location, '/sign-in');
      expect(find.text(l10n.signInEnded), findsOneWidget);
      expect(auth.currentAccount, isNull);
    });
  });

  group('a new request', () {
    const String newPath = '/parent/more/settings/privacy-requests/new';

    testWidgets('offers the kinds of AUTH-13 only', (tester) async {
      history(const <Map<String, Object?>>[]);
      await start(tester, location: newPath);
      for (final label in <String>[
        l10n.privacyKindAccess,
        l10n.privacyKindCorrection,
        l10n.privacyKindAccountDeletion,
        l10n.privacyKindConsentWithdrawal,
        l10n.privacyKindGrievance,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(l10n.privacyKindErasure), findsNothing);
      expect(find.text(l10n.privacyKindNomination), findsNothing);
      expect(
        find.text(l10n.privacyRequestDetailsHelp(max: 4000)),
        findsOneWidget,
      );
    });

    testWidgets('is sent with its kind and details, then confirmed', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(const <Map<String, Object?>>[]),
          ),
        )
        ..on(
          'GET',
          _requests,
          FakeResponse.json(
            200,
            privacyRequestPage(samplePrivacyRequests.sublist(0, 1)),
          ),
        )
        ..on(
          'POST',
          _requests,
          FakeResponse.json(201, samplePrivacyRequests.first),
        );
      final app = await start(tester);
      await app.tapFilled(l10n.privacyRequestsNew);
      expect(app.location, newPath);
      await app.choose(l10n.privacyKindCorrection);
      await app.enterDetails(
        '  Synthetic: the spelling of my name is wrong.  ',
      );
      await app.tapFilled(l10n.privacyRequestSubmit);

      final sent = backend.requestsTo('POST', _requests).single;
      expect(sent.body, <String, Object?>{
        'kind': 'correction',
        'details': 'Synthetic: the spelling of my name is wrong.',
      });
      expect(sent.authorization, 'Bearer ${FakeAuthGateway.token}');
      expect(find.text(l10n.privacyRequestSentTitle), findsOneWidget);
      expect(find.text(l10n.privacyRequestSentBody), findsOneWidget);
      expect(find.text(l10n.privacyStatusSubmitted), findsOneWidget);
      expect(
        find.text(
          l10n.privacyRequestReference(
            reference: '00000000-0000-4000-8000-0000000000e3',
          ),
        ),
        findsOneWidget,
      );
      // The form is gone, so the request cannot be sent again from here.
      expect(
        find.widgetWithText(FilledButton, l10n.privacyRequestSubmit),
        findsNothing,
      );

      await app.tapFilled(l10n.privacyRequestBackToList);
      expect(app.location, '/parent/more/settings/privacy-requests');
      expect(find.text(l10n.privacyRequestsEmpty), findsNothing);
      expect(find.text(l10n.privacyKindCorrection), findsOneWidget);
    });

    testWidgets('without details sends the kind only', (tester) async {
      history(const <Map<String, Object?>>[]);
      backend.on(
        'POST',
        _requests,
        FakeResponse.json(201, samplePrivacyRequests[1]),
      );
      final app = await start(tester, location: newPath);
      await app.choose(l10n.privacyKindAccess);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(
        backend.requestsTo('POST', _requests).single.body,
        <String, Object?>{'kind': 'access'},
      );
    });

    testWidgets('needs a kind', (tester) async {
      history(const <Map<String, Object?>>[]);
      final app = await start(tester, location: newPath);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(find.text(l10n.validationPrivacyRequestKind), findsOneWidget);
      expect(backend.requestsTo('POST', _requests), isEmpty);
      await app.choose(l10n.privacyKindGrievance);
      expect(find.text(l10n.validationPrivacyRequestKind), findsNothing);
    });

    testWidgets('refuses details longer than the API accepts', (tester) async {
      history(const <Map<String, Object?>>[]);
      final app = await start(tester, location: newPath);
      await app.choose(l10n.privacyKindGrievance);
      await app.enterDetails('x' * 4001);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(
        find.text(l10n.validationPrivacyRequestDetailsTooLong(max: 4000)),
        findsOneWidget,
      );
      expect(backend.requestsTo('POST', _requests), isEmpty);
      // Exactly the limit is accepted.
      backend.on(
        'POST',
        _requests,
        FakeResponse.json(201, samplePrivacyRequests.last),
      );
      await app.enterDetails('x' * 4000);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(backend.requestsTo('POST', _requests), hasLength(1));
    });

    testWidgets('is sent once, however often the button is pressed', (
      tester,
    ) async {
      history(const <Map<String, Object?>>[]);
      final answer = Completer<void>();
      backend.on(
        'POST',
        _requests,
        FakeResponse.json(201, samplePrivacyRequests[1], gate: answer.future),
      );
      final app = await start(tester, location: newPath);
      await app.choose(l10n.privacyKindAccess);
      final submit = find.widgetWithText(
        FilledButton,
        l10n.privacyRequestSubmit,
      );
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      // Twice in the same frame, then again while the answer is outstanding.
      await tester.tap(submit);
      await tester.tap(submit);
      // Long enough for the request to reach the API; the busy indicator keeps animating.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(submit, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(backend.requestsTo('POST', _requests), hasLength(1));
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.privacyRequestSentTitle), findsOneWidget);
      expect(backend.requestsTo('POST', _requests), hasLength(1));
    });

    testWidgets('asking to delete the account is confirmed first', (
      tester,
    ) async {
      history(const <Map<String, Object?>>[]);
      backend.on(
        'POST',
        _requests,
        FakeResponse.json(
          201,
          privacyRequestBody(
            '00000000-0000-4000-8000-0000000000f3',
            kind: 'account_deletion',
          ),
        ),
      );
      final app = await start(tester, location: newPath);
      await app.choose(l10n.privacyKindAccountDeletion);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(find.text(l10n.privacyRequestDeleteMessage), findsOneWidget);
      await app.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l10n.actionCancel),
        ),
      );
      expect(backend.requestsTo('POST', _requests), isEmpty);

      await app.tapFilled(l10n.privacyRequestSubmit);
      await app.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l10n.privacyRequestSubmit),
        ),
      );
      expect(
        backend.requestsTo('POST', _requests).single.body,
        <String, Object?>{'kind': 'account_deletion'},
      );
      expect(find.text(l10n.privacyRequestSentTitle), findsOneWidget);
      // Nothing else happened: the account is still signed in.
      expect(auth.currentAccount, isNotNull);
    });

    testWidgets('API problems are shown and the form stays', (tester) async {
      history(const <Map<String, Object?>>[]);
      backend
        ..on('POST', _requests, FakeResponse.problem(422, 'validation_failed'))
        ..on('POST', _requests, const FakeResponse.network());
      final app = await start(tester, location: newPath);
      await app.choose(l10n.privacyKindAccess);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(find.text('Synthetic problem validation_failed'), findsOneWidget);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(find.text(l10n.problemNetwork), findsOneWidget);
      expect(find.text(l10n.privacyRequestSentTitle), findsNothing);
      expect(app.location, newPath);
    });

    testWidgets('a sign-in that ended meanwhile leads to sign-in', (
      tester,
    ) async {
      history(const <Map<String, Object?>>[]);
      backend.on(
        'POST',
        _requests,
        FakeResponse.problem(401, 'authentication_required'),
      );
      final app = await start(tester, location: newPath);
      backend.only(
        'GET',
        _me,
        FakeResponse.problem(401, 'authentication_required'),
      );
      await app.choose(l10n.privacyKindAccess);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(app.location, '/sign-in');
      expect(find.text(l10n.signInEnded), findsOneWidget);
    });

    testWidgets('a deactivated account leads to the account error', (
      tester,
    ) async {
      history(const <Map<String, Object?>>[]);
      backend.on(
        'POST',
        _requests,
        FakeResponse.problem(403, 'account_inactive'),
      );
      final app = await start(tester, location: newPath);
      backend.only('GET', _me, FakeResponse.problem(403, 'account_inactive'));
      await app.choose(l10n.privacyKindAccess);
      await app.tapFilled(l10n.privacyRequestSubmit);
      expect(app.location, '/session-error');
      expect(app.container.read(sessionProvider), isA<SessionFailed>());
    });

    testWidgets('fits a 320 dp phone with large text', (tester) async {
      history(samplePrivacyRequests);
      final app = await start(tester, size: const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await app.go(newPath);
      expect(tester.takeException(), isNull);
    });
  });
}
