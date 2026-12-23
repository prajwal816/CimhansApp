import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// The support screen (PAR-14, criterion D5) against the fake API: everything from the clinic's
// settings, nothing invented. Synthetic clinic details only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const SignedIn _parent = SignedIn(accountType: AccountType.parent);

const String _notice =
    'Messages are answered during clinic hours. This app is not monitored for emergencies.';

void main() {
  late FakeApi backend;

  setUp(() => backend = FakeApi());

  Future<GoRouter> open(WidgetTester tester, [Map<String, Object?>? body]) {
    if (body != null) {
      backend.on('GET', clinicPath, FakeResponse.json(200, body));
    }
    setWindowSize(tester, const Size(400, 2600));
    return pumpRouterApp(
      tester,
      session: _parent,
      location: AppPaths.parentSupport,
      api: backend,
    );
  }

  testWidgets('the notice, urgent help and the clinic, from settings', (
    tester,
  ) async {
    await open(tester, clinicBody());

    // The notice exactly as the setting says (06-ui-spec.md §6.5).
    expect(find.text(_notice), findsOneWidget);
    expect(find.text(l10n.supportUrgentHeading), findsOneWidget);
    expect(find.text('Sample urgent-help line'), findsOneWidget);
    expect(find.text('5550100'), findsOneWidget);
    // The clinic: name, address without a PIN code that is not confirmed, contacts.
    expect(find.text('Sample Clinic'), findsOneWidget);
    expect(
      find.text('Sample Street 1\nSample Colony\nSample City, Sample State'),
      findsOneWidget,
    );
    expect(find.text('+15555550100'), findsOneWidget);
    expect(find.text('clinic@example.com'), findsOneWidget);
    expect(find.text('https://clinic.example.com/'), findsOneWidget);
    expect(find.text('In person, Online'), findsOneWidget);
    expect(find.text('English, Telugu, Hindi'), findsOneWidget);
    // Hours for every day, in clinic time.
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('9:00 AM – 6:00 PM'), findsNWidgets(5));
    expect(find.text('9:00 AM – 4:00 PM'), findsOneWidget);
    expect(find.text('Sunday'), findsOneWidget);
    expect(find.text(l10n.supportClosed), findsOneWidget);
    expect(find.text(l10n.supportTimezone), findsOneWidget);
    // Neither part is confirmed by CIMHANS yet (D12, D15).
    expect(find.text(l10n.dashboardNotConfirmed), findsNWidgets(2));
  });

  testWidgets('screen readers get each number and detail with its label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, clinicBody());
    // One node per row, as text: a text field would reach the web without the number in it.
    for (final (label, value) in <(String, String)>[
      ('Sample urgent-help line', '5550100'),
      (l10n.supportEmail, 'clinic@example.com'),
      (l10n.supportWebsite, 'https://clinic.example.com/'),
    ]) {
      expect(
        tester.getSemantics(find.text(value)),
        isSemantics(label: '$label\n$value', isTextField: false),
        reason: value,
      );
    }
    semantics.dispose();
  });

  testWidgets('confirmed details carry no marker; a PIN code is shown', (
    tester,
  ) async {
    await open(
      tester,
      clinicBody(
        detailsConfirmed: true,
        supportConfirmed: true,
        postalCode: '500000',
      ),
    );
    expect(find.text(l10n.dashboardNotConfirmed), findsNothing);
    expect(
      find.text(
        'Sample Street 1\nSample Colony\nSample City, Sample State 500000',
      ),
      findsOneWidget,
    );
  });

  testWidgets('no urgent-help numbers and no branch: said plainly', (
    tester,
  ) async {
    await open(
      tester,
      clinicBody(urgentHelp: const <Map<String, Object?>>[], noBranch: true),
    );
    expect(find.text(_notice), findsOneWidget);
    expect(find.text(l10n.supportUrgentNone), findsOneWidget);
    expect(find.text(l10n.supportNoBranch), findsOneWidget);
  });

  testWidgets('without the clinic data, the emergency notice stays', (
    tester,
  ) async {
    backend
      ..on('GET', clinicPath, const FakeResponse.network())
      ..on('GET', clinicPath, FakeResponse.json(200, clinicBody()));
    await open(tester);
    expect(find.text(l10n.supportUnavailable), findsOneWidget);
    expect(find.text(l10n.problemNetwork), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.actionRetry));
    await tester.pumpAndSettle();
    expect(find.text(_notice), findsOneWidget);
  });

  testWidgets('is reached from the parent\'s "More"', (tester) async {
    backend.on('GET', clinicPath, FakeResponse.json(200, clinicBody()));
    setWindowSize(tester, const Size(400, 2600));
    final router = await pumpRouterApp(
      tester,
      session: _parent,
      location: '/parent/more',
      api: backend,
    );
    await tester.tap(find.text(l10n.navSupport));
    await tester.pumpAndSettle();
    expect(currentLocation(router), AppPaths.parentSupport);
    expect(find.text(_notice), findsOneWidget);
  });

  test('Indian numbers are spaced for reading, others are left alone', () {
    expect(phoneForReading('+910000012345'), '+91 00000 12345');
    expect(phoneForReading('+15555550100'), '+15555550100');
    expect(phoneForReading('+9195156'), '+9195156');
  });
}
