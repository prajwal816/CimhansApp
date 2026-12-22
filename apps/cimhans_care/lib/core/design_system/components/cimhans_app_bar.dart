import 'package:cimhans_care/core/design_system/components/brand_logo.dart';
import 'package:material_ui/material_ui.dart';

/// App bar on the brand black with the logo slot. Pass [title] for screens that show their own
/// title instead of the logo, and [leading] for a button before it (for example "Back").
class CimhansAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CimhansAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions = const <Widget>[],
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    title: title ?? const BrandLogo(),
    leading: leading,
    actions: actions,
  );
}
