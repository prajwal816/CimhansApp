import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/idle_lock.dart';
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
    final signedIn = session is SignedIn ? session : null;
    return PopScope(
      // Android's back button: pages inside a destination close first (their own navigator);
      // on the first screen of another destination it returns to the first destination, and
      // only there does the app close (Android's fixed start destination). The web's browser
      // history does not come through here.
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          navigationShell.goBranch(0);
        }
      },
      child: IdleLock(
        minutes: signedIn?.idleLockMinutes,
        child: AdaptiveShellScaffold(
          spec: spec,
          permissions: signedIn?.permissions ?? const <String>{},
          currentPath: location,
          selectedIndex: navigationShell.currentIndex,
          // Choosing the current destination again returns to its first screen.
          onSelectIndex: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
          onSelectPath: (path) => GoRouter.of(context).go(path),
          body: navigationShell,
        ),
      ),
    );
  }
}
