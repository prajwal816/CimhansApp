import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  group('phone navigation bar', () {
    for (final spec in RoleShellSpec.all) {
      for (final textScale in <double>[1, 2]) {
        testWidgets(
          '${spec.accountType.name}: every label is whole, on one line and inside '
          'its destination at 320 dp, text scale $textScale',
          (tester) async {
            setWindowSize(tester, const Size(320, 640));
            await pumpRouterApp(
              tester,
              session: SignedIn(accountType: spec.accountType),
              location: spec.homePath,
              textScale: textScale,
            );
            final context = tester.element(find.byType(Scaffold).first);
            final l10n = AppLocalizations.of(context);
            for (final destination in spec.barDestinations) {
              final label = destination.item.label(l10n);
              final text = find.descendant(
                of: find.byType(InkWell),
                matching: find.text(label),
              );
              expect(text, findsOneWidget, reason: label);
              final paragraph = tester.renderObject<RenderParagraph>(text);
              expect(paragraph.maxLines, 1, reason: label);
              expect(paragraph.didExceedMaxLines, isFalse, reason: label);
              final item = tester.getRect(
                find.ancestor(of: text, matching: find.byType(InkWell)).first,
              );
              final shown = tester.getRect(text);
              expect(
                shown.left >= item.left - 0.5 &&
                    shown.right <= item.right + 0.5 &&
                    shown.top >= item.top - 0.5 &&
                    shown.bottom <= item.bottom + 0.5,
                isTrue,
                reason: '$label: $shown is not inside $item',
              );
            }
          },
        );
      }
    }

    testWidgets(
      'marks the current destination as selected for screen readers',
      (tester) async {
        final handle = tester.ensureSemantics();
        setWindowSize(tester, const Size(360, 800));
        await pumpRouterApp(
          tester,
          session: const SignedIn(accountType: AccountType.parent),
          location: RoleShellSpec.parent.homePath,
        );
        // The page heading is also "Home"; the bar's node is the one with the tab hint.
        SemanticsNode tab(String label, int position) => find.semantics
            .byPredicate(
              (node) =>
                  node.label == label && node.hint == 'Tab $position of 5',
            )
            .evaluate()
            .single;
        expect(
          tab('Home', 1),
          isSemantics(isButton: true, isSelected: true, hasTapAction: true),
        );
        expect(
          tab('Activities', 2),
          isSemantics(isButton: true, isSelected: false, hasTapAction: true),
        );
        handle.dispose();
      },
    );
  });
}
