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
      // A card that does something when tapped is a button for screen readers. Inside the card,
      // whose own node holds the tap: on the web a card with a node of its own inside (a status
      // chip, say) would otherwise be announced as a group.
      child: onTap == null
          ? content
          : Semantics(
              button: true,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }
}
