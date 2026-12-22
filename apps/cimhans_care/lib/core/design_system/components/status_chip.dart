import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The meaning a status colour carries. Colour is never the only signal: every chip has an icon
/// and a text label.
enum StatusTone {
  neutral(Icons.radio_button_unchecked),
  info(Icons.info_outline),
  success(Icons.check_circle_outline),
  warning(Icons.schedule),
  error(Icons.error_outline);

  const StatusTone(this.icon);

  /// Default icon for the tone.
  final IconData icon;

  Color colorIn(CimhansPalette palette) => switch (this) {
    StatusTone.neutral => palette.textSecondary,
    StatusTone.info => palette.info,
    StatusTone.success => palette.success,
    StatusTone.warning => palette.warning,
    StatusTone.error => palette.error,
  };
}

/// A status shown as icon + text + colour, never colour alone (`docs/06-ui-spec.md` §1).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;

  /// Overrides the tone's default icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final color = tone.colorIn(palette);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: palette.surface,
          shape: StadiumBorder(side: BorderSide(color: color)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CimhansSpacing.sm,
            vertical: CimhansSpacing.xxs + 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon ?? tone.icon,
                size: CimhansSizes.inlineIcon,
                color: color,
              ),
              const SizedBox(width: CimhansSpacing.xxs + 2),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
