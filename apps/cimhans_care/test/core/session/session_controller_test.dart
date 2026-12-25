import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_auth_gateway.dart';

const AuthAccount _verified = AuthAccount(
  uid: 'synthetic-uid',
  email: 'sample.parent@example.com',
  emailVerified: true,
);

const String _me = '/api/v1/me';
const String _signOutEverywhere = '/api/v1/me/sign-out-everywhere';

/// Lets streams, microtasks and the fake API's answers run.
Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeApi backend;
  late FakeAuthGateway auth;

  ProviderContainer start({AuthGateway? gateway}) {
    final container = ProviderContainer(
      overrides: fakeBackendOverrides(gateway ?? auth, backend),
    );
    addTearDown(container.dispose);
    // Keeps the session alive, as the router does in the app.
    container.listen<Session>(sessionProvider, (previous, next) {});
    return container;
  }

  setUp(() {
    backend = FakeApi();
    auth = FakeAuthGateway();
  });

  tearDown(() => auth.close());

  test('a build without sign-in is signed out at once', () async {
    final container = start(gateway: const UnavailableAuthGateway());
    expect(container.read(sessionProvider), isA<SignedOut>());
    await _settle();
    expect(container.read(sessionProvider), isA<SignedOut>());
    expect(backend.requests, isEmpty);
  });

  test('starts loading; nobody signed in means no API call', () async {
    final container = start();
    expect(container.read(sessionProvider), isA<SessionLoading>());
    await _settle();
    expect(
      container.read(sessionProvider),
      isA<SignedOut>().having((s) => s.ended, 'ended', isFalse),
    );
    expect(backend.requests, isEmpty);
  });

  test(
    'an unverified email address comes first, without an API call',
    () async {
      auth.emit(
        const AuthAccount(
          uid: 'synthetic-uid',
          email: 'sample.parent@example.com',
          emailVerified: false,
        ),
      );
      final container = start();
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<EmailNotVerified>().having(
          (s) => s.email,
          'email',
          'sample.parent@example.com',
        ),
      );
      expect(backend.requests, isEmpty);
    },
  );

  test('a verified sign-in without an account must register', () async {
    backend.on('GET', _me, FakeResponse.problem(403, 'registration_required'));
    auth.emit(_verified);
    final container = start();
    await _settle();
    expect(
      container.read(sessionProvider),
      isA<RegistrationRequired>().having(
        (s) => s.email,
        'email',
        'sample.parent@example.com',
      ),
    );
  });

  test('the server decides the account type and the permissions', () async {
    backend.on(
      'GET',
      _me,
      FakeResponse.json(
        200,
        meBody(
          accountType: 'admin',
          fullName: 'Sample Front Desk',
          email: 'sample.front.desk@example.com',
          permissions: <String>['profile.manage_own', 'guardians.verify'],
          mfaRequired: true,
          mfaSatisfied: true,
        ),
      ),
    );
    auth.emit(_verified);
    final container = start();
    await _settle();
    final session = container.read(sessionProvider);
    expect(session, isA<SignedIn>());
    session as SignedIn;
    expect(session.accountType, AccountType.admin);
    expect(session.permissions, <String>{
      'profile.manage_own',
      'guardians.verify',
    });
    expect(session.can('guardians.verify'), isTrue);
    expect(session.can('patients.view_assigned'), isFalse);
    expect(session.fullName, 'Sample Front Desk');
    expect(session.email, 'sample.front.desk@example.com');
    expect(
      backend.requests.single.authorization,
      'Bearer ${FakeAuthGateway.token}',
    );
  });

  test(
    'staff without a second factor set one up before anything else',
    () async {
      backend.on(
        'GET',
        _me,
        FakeResponse.json(
          200,
          meBody(
            accountType: 'therapist',
            mfaRequired: true,
            // Documents are pending too: the second factor still comes first, as on the server.
            pendingConsents: <Map<String, Object?>>[
              documentSummary(requiredDocuments.first),
            ],
          ),
        ),
      );
      auth.emit(_verified);
      final container = start();
      await _settle();
      expect(container.read(sessionProvider), isA<SecondFactorSetupRequired>());
    },
  );

  test('pending documents are reviewed before the shell', () async {
    backend.on(
      'GET',
      _me,
      FakeResponse.json(
        200,
        meBody(
          pendingConsents: <Map<String, Object?>>[
            documentSummary(requiredDocuments.last),
          ],
        ),
      ),
    );
    auth.emit(_verified);
    final container = start();
    await _settle();
    expect(
      container.read(sessionProvider),
      isA<ConsentRequired>()
          .having((s) => s.pendingDocumentIds, 'pending', <String>{
            requiredDocuments.last['id']! as String,
          })
          .having((s) => s.language, 'language', api.Language.en),
    );
  });

  test(
    'a sign-in the API no longer accepts ends here too, and says so',
    () async {
      backend.on(
        'GET',
        _me,
        FakeResponse.problem(401, 'authentication_required'),
      );
      auth.emit(_verified);
      final container = start();
      container.read(pendingInvitationProvider.notifier).remember('synthetic');
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<SignedOut>().having((s) => s.ended, 'ended', isTrue),
      );
      expect(auth.calls, contains('signOut'));
      expect(auth.currentAccount, isNull);
      expect(container.read(pendingInvitationProvider), isNull);
    },
  );

  test('a conflict about another employee is not a session change', () async {
    backend.on(
      'GET',
      _me,
      FakeResponse.json(200, meBody(accountType: 'admin')),
    );
    auth.emit(_verified);
    final container = start();
    await _settle();
    final lookups = backend.requestsTo('GET', _me).length;
    final controller = container.read(sessionProvider.notifier);
    // M04: assigning, inviting or approving an employee who left answers 409 employee_inactive;
    // the screen says so and the session stays as it is.
    expect(
      await controller.recheckAfter(
        const ApiProblem(status: 409, code: 'employee_inactive'),
      ),
      isFalse,
    );
    expect(
      await controller.recheckAfter(
        const ApiProblem(status: 401, code: 'account_inactive'),
      ),
      isTrue,
    );
    await _settle();
    expect(backend.requestsTo('GET', _me).length, lookups + 1);
  });

  for (final (status, code) in <(int, String)>[
    (401, 'account_inactive'),
    (500, 'internal_error'),
  ]) {
    test('$status $code is shown with the problem and its reference', () async {
      backend.on('GET', _me, FakeResponse.problem(status, code));
      auth.emit(_verified);
      final container = start();
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<SessionFailed>()
            .having((s) => s.problem.code, 'code', code)
            .having((s) => s.problem.status, 'status', status)
            .having(
              (s) => s.problem.requestId,
              'requestId',
              'synthetic-request-id',
            ),
      );
      // Still signed in with the provider: only the API said no.
      expect(auth.calls, isNot(contains('signOut')));
    });
  }

  test(
    'an answer without the agreed shape is a failure, not a session',
    () async {
      backend.on(
        'GET',
        _me,
        const FakeResponse.json(200, <String, Object?>{
          'accountType': 'parent',
        }),
      );
      auth.emit(_verified);
      final container = start();
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<SessionFailed>().having(
          (s) => s.problem,
          'problem',
          ApiProblem.unexpectedResponse,
        ),
      );
    },
  );

  test(
    'without a connection the lookup fails; refresh() tries again',
    () async {
      backend
        ..on('GET', _me, const FakeResponse.network())
        ..on('GET', _me, FakeResponse.json(200, meBody()));
      auth.emit(_verified);
      final container = start();
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<SessionFailed>().having(
          (s) => s.problem,
          'problem',
          ApiProblem.network,
        ),
      );
      await container.read(sessionProvider.notifier).refresh();
      expect(container.read(sessionProvider), isA<SignedIn>());
    },
  );

  test('token refreshes report the same account: no new lookup', () async {
    backend.on('GET', _me, FakeResponse.json(200, meBody()));
    auth.emit(_verified);
    final container = start();
    await _settle();
    auth
      ..emit(_verified)
      ..emit(_verified);
    await _settle();
    expect(backend.requestsTo('GET', _me), hasLength(1));
    expect(container.read(sessionProvider), isA<SignedIn>());
  });

  test('a newly verified email address is looked up', () async {
    backend.on('GET', _me, FakeResponse.json(200, meBody()));
    auth.emit(
      const AuthAccount(
        uid: 'synthetic-uid',
        email: 'sample.parent@example.com',
        emailVerified: false,
      ),
    );
    final container = start();
    await _settle();
    expect(container.read(sessionProvider), isA<EmailNotVerified>());
    auth.emit(_verified);
    await _settle();
    expect(container.read(sessionProvider), isA<SignedIn>());
  });

  test('an answer that arrives after signing out is ignored', () async {
    final answer = Completer<void>();
    backend.on(
      'GET',
      _me,
      FakeResponse.json(200, meBody(), gate: answer.future),
    );
    auth.emit(_verified);
    final container = start();
    await _settle();
    expect(container.read(sessionProvider), isA<SessionLoading>());
    await container.read(sessionProvider.notifier).signOut();
    answer.complete();
    await _settle();
    expect(container.read(sessionProvider), isA<SignedOut>());
  });

  test('an answer for an earlier account is ignored', () async {
    final first = Completer<void>();
    backend
      ..on(
        'GET',
        _me,
        FakeResponse.json(
          200,
          meBody(accountType: 'therapist'),
          gate: first.future,
        ),
      )
      ..on('GET', _me, FakeResponse.json(200, meBody()));
    auth.emit(_verified);
    final container = start();
    await _settle();
    auth.emit(
      const AuthAccount(
        uid: 'synthetic-other-uid',
        email: 'sample.other.parent@example.com',
        emailVerified: true,
      ),
    );
    await _settle();
    first.complete();
    await _settle();
    expect(
      container.read(sessionProvider),
      isA<SignedIn>().having((s) => s.accountType, 'type', AccountType.parent),
    );
  });

  test(
    'accept() takes the account an account-creating call returned',
    () async {
      backend.on(
        'GET',
        _me,
        FakeResponse.problem(403, 'registration_required'),
      );
      auth.emit(_verified);
      final container = start();
      await _settle();
      // The same body as the API's 201 answer to POST /auth/register-parent.
      container
          .read(sessionProvider.notifier)
          .accept(api.MeDto.fromJson(meBody()));
      expect(
        container.read(sessionProvider),
        isA<SignedIn>().having(
          (s) => s.accountType,
          'type',
          AccountType.parent,
        ),
      );
    },
  );

  test(
    'signOut() signs out of the provider and forgets an invitation',
    () async {
      backend.on('GET', _me, FakeResponse.json(200, meBody()));
      auth.emit(_verified);
      final container = start();
      await _settle();
      container.read(pendingInvitationProvider.notifier).remember('synthetic');
      await container.read(sessionProvider.notifier).signOut();
      await _settle();
      expect(
        container.read(sessionProvider),
        isA<SignedOut>().having((s) => s.ended, 'ended', isFalse),
      );
      expect(auth.calls.last, 'signOut');
      expect(container.read(pendingInvitationProvider), isNull);
    },
  );

  test('a failing provider sign-out still ends the session here', () async {
    backend.on('GET', _me, FakeResponse.json(200, meBody()));
    auth.emit(_verified);
    final container = start();
    await _settle();
    auth.failNext['signOut'] = const AuthFailure(AuthFailureReason.network);
    await container.read(sessionProvider.notifier).signOut();
    expect(container.read(sessionProvider), isA<SignedOut>());
  });

  test(
    'sign out everywhere: the API first, signed in, then this device',
    () async {
      backend
        ..on('GET', _me, FakeResponse.json(200, meBody()))
        ..on('POST', _signOutEverywhere, const FakeResponse.noContent());
      auth.emit(_verified);
      final container = start();
      await _settle();
      await container.read(sessionProvider.notifier).signOutEverywhere();
      await _settle();
      expect(
        backend.requestsTo('POST', _signOutEverywhere).single.authorization,
        'Bearer ${FakeAuthGateway.token}',
      );
      expect(auth.calls.last, 'signOut');
      expect(container.read(sessionProvider), isA<SignedOut>());
    },
  );

  test(
    'sign out everywhere fails without a connection: nothing changes',
    () async {
      backend
        ..on('GET', _me, FakeResponse.json(200, meBody()))
        ..on('POST', _signOutEverywhere, const FakeResponse.network());
      auth.emit(_verified);
      final container = start();
      await _settle();
      await expectLater(
        container.read(sessionProvider.notifier).signOutEverywhere(),
        throwsA(ApiProblem.network),
      );
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(auth.calls, isNot(contains('signOut')));
    },
  );
}
