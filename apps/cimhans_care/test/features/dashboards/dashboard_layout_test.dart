import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

// The first screens and Support at every width of the assignment, at 100 % and 200 % text:
// nothing overflows (an overflow fails the test). The window is tall, so that every section is
// laid out, not only the first screenful.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const List<double> _widths = <double>[
  320,
  360,
  390,
  412,
  600,
  768,
  1024,
  1280,
  1440,
];

typedef _Screen = ({String name, Session session, String location});

const List<_Screen> _screens = <_Screen>[
  (
    name: 'parent home',
    session: SignedIn(
      accountType: AccountType.parent,
      fullName: 'Sample Parent',
    ),
    location: AppPaths.parentHome,
  ),
  (
    name: 'therapist today',
    session: SignedIn(
      accountType: AccountType.therapist,
      fullName: 'Sample Speech Therapist',
    ),
    location: AppPaths.therapistHome,
  ),
  (
    name: 'admin overview',
    session: SignedIn(
      accountType: AccountType.admin,
      permissions: Permissions.adminSections,
    ),
    location: AppPaths.adminHome,
  ),
  (
    name: 'support',
    session: SignedIn(accountType: AccountType.parent),
    location: AppPaths.parentSupport,
  ),
];

void main() {
  for (final screen in _screens) {
    for (final width in _widths) {
      for (final textScale in <double>[1, 2]) {
        testWidgets(
          '${screen.name} at $width dp, text ${(textScale * 100).toInt()} %',
          (tester) async {
            setWindowSize(tester, Size(width, 9000));
            await pumpRouterApp(
              tester,
              session: screen.session,
              location: screen.location,
              textScale: textScale,
            );
            expect(tester.takeException(), isNull);
            final table = find.widgetWithText(TextButton, l10n.chartShowTable);
            if (table.evaluate().isNotEmpty) {
              await tester.tap(table);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(find.byType(Table), findsOneWidget);
            }
          },
        );
      }
    }
  }
}
