import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Stand-in for a destination that later milestones build (M03–M08). Shows its title only;
/// there is no sample content that could be mistaken for real data.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.item});

  final NavItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: CimhansSpacing.pagePadding(context),
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(item.label(l10n), style: textTheme.headlineMedium),
        ),
        const SizedBox(height: CimhansSpacing.xs),
        Text(
          l10n.placeholderBody,
          style: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
        ),
      ],
    );
  }
}
