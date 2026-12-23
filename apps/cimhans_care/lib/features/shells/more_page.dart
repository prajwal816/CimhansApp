import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The "More" destination: the remaining sections the user may open.
class MorePage extends StatelessWidget {
  const MorePage({
    super.key,
    required this.spec,
    required this.permissions,
    required this.onOpen,
  });

  final RoleShellSpec spec;
  final Set<String> permissions;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = CimhansSpacing.pagePadding(context);
    // The list tiles' own Material: during a page transition the route paints a background
    // between the page and the scaffold, which would otherwise hide their ink.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: EdgeInsets.symmetric(vertical: padding.top),
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: padding.left),
            child: Semantics(
              header: true,
              child: Text(
                l10n.navMore,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          const SizedBox(height: CimhansSpacing.xs),
          for (final destination in spec.more)
            if (destination.visibleWith(permissions))
              ListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: padding.left),
                leading: Icon(destination.item.icon),
                title: Text(destination.item.label(l10n)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(destination.path),
              ),
        ],
      ),
    );
  }
}
