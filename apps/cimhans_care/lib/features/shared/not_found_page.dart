import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shown for any address the app does not know.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const CimhansAppBar(),
    body: NotFoundState(onAction: () => context.go(AppPaths.root)),
  );
}
