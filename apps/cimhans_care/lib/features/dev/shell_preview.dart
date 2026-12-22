import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/features/shells/adaptive_shell_scaffold.dart';
import 'package:cimhans_care/features/shells/more_page.dart';
import 'package:cimhans_care/features/shells/placeholder_page.dart';
import 'package:material_ui/material_ui.dart';

/// A role shell with local navigation state, for the `dev` design gallery. It does not touch
/// the session or the router: previewing a shell never signs anyone in or switches roles.
class ShellPreview extends StatefulWidget {
  const ShellPreview({
    super.key,
    required this.spec,
    required this.permissions,
  });

  final RoleShellSpec spec;

  /// Synthetic permissions for the preview.
  final Set<String> permissions;

  @override
  State<ShellPreview> createState() => _ShellPreviewState();
}

class _ShellPreviewState extends State<ShellPreview> {
  late String _path = widget.spec.homePath;

  void _go(String path) => setState(() => _path = path);

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final destination = <ShellDestination>[
      ...spec.primary,
      ...spec.more,
    ].where((candidate) => candidate.path == _path).firstOrNull;
    final Widget body = _path == spec.morePath
        ? MorePage(spec: spec, permissions: widget.permissions, onOpen: _go)
        : PlaceholderPage(item: destination?.item ?? spec.primary.first.item);
    return AdaptiveShellScaffold(
      spec: spec,
      permissions: widget.permissions,
      currentPath: _path,
      selectedIndex: spec.barIndexFor(_path),
      onSelectIndex: (index) => _go(spec.barDestinations[index].path),
      onSelectPath: _go,
      body: body,
    );
  }
}
