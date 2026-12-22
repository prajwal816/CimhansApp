import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Navigation layout by available width (`docs/06-ui-spec.md` §5).
enum ShellLayout {
  /// Under 600 dp: bottom navigation bar.
  bottomBar,

  /// 600–839 dp: navigation rail.
  rail,

  /// 840–1199 dp: extended navigation rail.
  extendedRail,

  /// From 1200 dp: permanent side navigation and content centred at up to 1200 dp.
  sideNavigation;

  static ShellLayout forWidth(double width) {
    if (width < CimhansBreakpoints.medium) {
      return ShellLayout.bottomBar;
    }
    if (width < CimhansBreakpoints.expanded) {
      return ShellLayout.rail;
    }
    if (width < CimhansBreakpoints.large) {
      return ShellLayout.extendedRail;
    }
    return ShellLayout.sideNavigation;
  }
}

/// The frame of a role shell: app bar with the logo, navigation for the width, and [body].
///
/// It knows nothing about routing, so the design gallery can show it with synthetic data.
class AdaptiveShellScaffold extends StatelessWidget {
  const AdaptiveShellScaffold({
    super.key,
    required this.spec,
    required this.permissions,
    required this.currentPath,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onSelectPath,
    required this.body,
  });

  final RoleShellSpec spec;

  /// Permissions of the signed-in user; destinations that need others are not shown.
  final Set<String> permissions;

  /// Location being shown, used to highlight "More" items in the side navigation.
  final String currentPath;

  /// Index into [RoleShellSpec.barDestinations].
  final int selectedIndex;

  /// Called with an index into [RoleShellSpec.barDestinations].
  final ValueChanged<int> onSelectIndex;

  /// Called with the path of a "More" item chosen in the side navigation.
  final ValueChanged<String> onSelectPath;

  final Widget body;

  static const double _sideNavigationWidth = 288;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = ShellLayout.forWidth(constraints.maxWidth);
      return Scaffold(
        appBar: const CimhansAppBar(),
        body: switch (layout) {
          ShellLayout.bottomBar => body,
          ShellLayout.rail || ShellLayout.extendedRail => Row(
            children: <Widget>[
              _Rail(
                spec: spec,
                extended: layout == ShellLayout.extendedRail,
                selectedIndex: selectedIndex,
                onSelectIndex: onSelectIndex,
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
          ShellLayout.sideNavigation => Row(
            children: <Widget>[
              SizedBox(
                width: _sideNavigationWidth,
                child: _SideNavigation(
                  spec: spec,
                  permissions: permissions,
                  currentPath: currentPath,
                  selectedIndex: selectedIndex,
                  onSelectIndex: onSelectIndex,
                  onSelectPath: onSelectPath,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: CimhansBreakpoints.maxContentWidth,
                    ),
                    child: body,
                  ),
                ),
              ),
            ],
          ),
        },
        bottomNavigationBar: layout == ShellLayout.bottomBar
            ? _BottomBar(
                spec: spec,
                selectedIndex: selectedIndex,
                onSelectIndex: onSelectIndex,
              )
            : null,
      );
    },
  );
}

/// Bottom navigation for phones.
///
/// Material's [NavigationBar] wraps a label that is wider than its destination in the middle of
/// the word ("Appointme" / "nts" at 360 dp). This bar keeps Material's look and behaviour
/// (indicator, filled icon when selected, tooltip, "Tab n of m" for screen readers, label text
/// scale limited to 1.3) but shrinks such a label until it fits, so a label is always shown
/// whole (`docs/06-ui-spec.md` §8).
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.spec,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final RoleShellSpec spec;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;

  static const double _height = 80;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final destinations = spec.barDestinations;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CimhansSizes.maxNavigationTextScale,
      child: Semantics(
        label: l10n.navigationLabel,
        container: true,
        explicitChildNodes: true,
        child: Material(
          color: Theme.of(context).navigationBarTheme.backgroundColor,
          shape: Border(top: BorderSide(color: palette.divider)),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: _height,
              child: Row(
                children: <Widget>[
                  for (final (index, destination) in destinations.indexed)
                    Expanded(
                      child: _BottomBarItem(
                        item: destination.item,
                        label: destination.item.label(l10n),
                        selected: index == selectedIndex,
                        position: index + 1,
                        count: destinations.length,
                        onTap: () => onSelectIndex(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({
    required this.item,
    required this.label,
    required this.selected,
    required this.position,
    required this.count,
    required this.onTap,
  });

  final NavItem item;
  final String label;
  final bool selected;
  final int position;
  final int count;
  final VoidCallback onTap;

  static const Size _indicatorSize = Size(64, 32);

  @override
  Widget build(BuildContext context) {
    final barTheme = Theme.of(context).navigationBarTheme;
    final states = <WidgetState>{if (selected) WidgetState.selected};
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      hint: MaterialLocalizations.of(context)
          .tabLabel(tabIndex: position, tabCount: count),
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: _indicatorSize.width,
                  height: _indicatorSize.height,
                  decoration: selected
                      ? ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: barTheme.indicatorColor,
                        )
                      : null,
                  child: Icon(
                    selected ? item.selectedIcon : item.icon,
                    color: barTheme.iconTheme?.resolve(states)?.color,
                  ),
                ),
                const SizedBox(height: CimhansSpacing.xxs),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CimhansSpacing.xxs,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: barTheme.labelTextStyle?.resolve(states),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.spec,
    required this.extended,
    required this.selectedIndex,
    required this.onSelectIndex,
  });

  final RoleShellSpec spec;
  final bool extended;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CimhansSizes.maxNavigationTextScale,
      child: Semantics(
        label: l10n.navigationLabel,
        container: true,
        explicitChildNodes: true,
        child: NavigationRail(
          extended: extended,
          labelType: extended ? null : NavigationRailLabelType.all,
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelectIndex,
          destinations: <NavigationRailDestination>[
            for (final destination in spec.barDestinations)
              NavigationRailDestination(
                icon: Icon(destination.item.icon),
                selectedIcon: Icon(destination.item.selectedIcon),
                label: Text(destination.item.label(l10n)),
              ),
          ],
        ),
      ),
    );
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.spec,
    required this.permissions,
    required this.currentPath,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.onSelectPath,
  });

  final RoleShellSpec spec;
  final Set<String> permissions;
  final String currentPath;
  final int selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<String> onSelectPath;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final more = <ShellDestination>[
      for (final destination in spec.more)
        if (destination.visibleWith(permissions)) destination,
    ];
    final moreIndex = more.indexWhere(
      (destination) =>
          currentPath == destination.path ||
          currentPath.startsWith('${destination.path}/'),
    );
    final int? selected = moreIndex >= 0
        ? spec.primary.length + moreIndex
        : (selectedIndex < spec.primary.length ? selectedIndex : null);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CimhansSizes.maxNavigationTextScale,
      child: Semantics(
        label: l10n.navigationLabel,
        container: true,
        explicitChildNodes: true,
        child: NavigationDrawer(
          selectedIndex: selected,
          onDestinationSelected: (index) => index < spec.primary.length
              ? onSelectIndex(index)
              : onSelectPath(more[index - spec.primary.length].path),
          children: <Widget>[
            const SizedBox(height: CimhansSpacing.sm),
            for (final destination in spec.primary)
              _drawerDestination(destination, l10n),
            if (more.isNotEmpty) ...<Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: CimhansSpacing.xl - CimhansSpacing.xxs,
                  vertical: CimhansSpacing.xs,
                ),
                child: Divider(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CimhansSpacing.xl - CimhansSpacing.xxs,
                  CimhansSpacing.xs,
                  CimhansSpacing.md,
                  CimhansSpacing.xs,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.navMore,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final destination in more)
                _drawerDestination(destination, l10n),
            ],
          ],
        ),
      ),
    );
  }

  static NavigationDrawerDestination _drawerDestination(
    ShellDestination destination,
    AppLocalizations l10n,
  ) => NavigationDrawerDestination(
    icon: Icon(destination.item.icon),
    selectedIcon: Icon(destination.item.selectedIcon),
    label: Flexible(
      child: Text(
        destination.item.label(l10n),
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
