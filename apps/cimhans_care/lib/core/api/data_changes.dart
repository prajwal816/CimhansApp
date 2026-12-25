import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts the changes the API accepted from this app in this session.
///
/// Screens that show data load it again when the count goes up and they are not the page in
/// use: a list beneath the record that was changed (the record's page is opened on top of it)
/// and the pages of other tabs would otherwise keep showing what they loaded before the change.
/// The page where the change was made loads its own data again, as it always has.
final dataChangesProvider = NotifierProvider<DataChanges, int>(DataChanges.new);

class DataChanges extends Notifier<int> {
  @override
  int build() => 0;

  /// After every change the API accepted.
  void changed() => state++;
}

/// Whether [context] is on the page the person is using: the top page of the tab that is shown.
/// A dialog or a menu open over the page does not count as leaving it.
bool isPageInUse(BuildContext context) =>
    (ModalRoute.isCurrentOf(context) ?? true) &&
    TickerMode.getValuesNotifier(context).value.enabled;
