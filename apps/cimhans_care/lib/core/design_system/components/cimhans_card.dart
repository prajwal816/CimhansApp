import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A surface separated from the page by a 1 dp outline rather than a shadow.
class CimhansCard extends StatelessWidget {
  const CimhansCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(CimhansSpacing.md),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
