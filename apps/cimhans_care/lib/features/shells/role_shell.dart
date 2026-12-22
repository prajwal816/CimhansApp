import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/shells/adaptive_shell_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The shell of one account type, connected to the router. Each main destination keeps its own
/// navigation stack (go_router `StatefulShellRoute`).
class RoleShell extends ConsumerWidget {
  const RoleShell({
    super.key,
    required this.spec,
    required this.navigationShell,
    required this.location,
  });

  final RoleShellSpec spec;
  final StatefulNavigationShell navigationShell;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return AdaptiveShellScaffold(
      spec: spec,
      permissions: session is SignedIn ? session.permissions : const <String>{},
      currentPath: location,
      selectedIndex: navigationShell.currentIndex,
      // Choosing the current destination again returns to its first screen.
      onSelectIndex: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      ),
      onSelectPath: (path) => GoRouter.of(context).go(path),
      body: navigationShell,
    );
  }
}
