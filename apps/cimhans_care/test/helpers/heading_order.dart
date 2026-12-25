import 'dart:async';

import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Headings are read before the text of their section (`docs/06-ui-spec.md` §8).
///
/// A screen reader reads a node's own text before the nodes inside it. A heading that is a node
/// of its own inside a node that also holds text (a card or a list item that takes in the plain
/// texts below its heading) is therefore read after that text: TalkBack read "No other verified
/// guardians." before the heading "Other guardians" (M04, found on a phone).
///
/// The names of groups are announced before what the group holds, by design: the navigation
/// ("Main navigation", and "Navigation menu" from Material's drawer).
final AccessibilityGuideline headingOrderGuideline = _HeadingOrderGuideline(
  groupNames: <String>{
    lookupAppLocalizations(const Locale('en')).navigationLabel,
    const DefaultMaterialLocalizations().drawerLabel,
  },
);

class _HeadingOrderGuideline extends AccessibilityGuideline {
  const _HeadingOrderGuideline({required this.groupNames});

  final Set<String> groupNames;

  @override
  String get description =>
      'Headings should be read before the text of their section';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var result = const Evaluation.pass();
    for (final view in tester.binding.renderViews) {
      result += _traverse(view.owner!.semanticsOwner!.rootSemanticsNode!);
    }
    return result;
  }

  Evaluation _traverse(SemanticsNode node) {
    var result = const Evaluation.pass();
    node.visitChildren((child) {
      result += _traverse(child);
      return true;
    });
    if (node.isMergedIntoParent ||
        node.isInvisible ||
        node.flagsCollection.isHidden) {
      return result;
    }
    final data = node.getSemanticsData();
    if (data.label.trim().isEmpty ||
        data.flagsCollection.isHeader ||
        groupNames.contains(data.label)) {
      return result;
    }
    final heading = _headingInside(node);
    if (heading != null) {
      result += Evaluation.fail(
        '"${data.label}" is read before the heading '
        '"${heading.getSemanticsData().label}" inside it: $node',
      );
    }
    return result;
  }

  /// The first heading among the nodes inside [node] that a screen reader reads on their own.
  /// Nodes merged into their parent are part of its text, in the order shown.
  SemanticsNode? _headingInside(SemanticsNode node) {
    SemanticsNode? found;
    node.visitChildren((child) {
      if (child.isMergedIntoParent || child.isInvisible) {
        return true;
      }
      if (child.getSemanticsData().flagsCollection.isHeader) {
        found = child;
      } else {
        found = _headingInside(child);
      }
      return found == null;
    });
    return found;
  }
}
