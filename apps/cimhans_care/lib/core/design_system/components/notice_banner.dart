import 'package:cimhans_care/core/design_system/components/status_chip.dart';
import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A notice inside a page, such as a form error or "NOT LEGAL TEXT": the tone's icon and text on
/// the surface, outlined in the tone's colour (colour is never the only signal). With
/// [liveRegion] screen readers announce it when it appears or changes.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.message,
    required this.tone,
    this.title,
    this.liveRegion = false,
  });

  final String message;
  final String? title;
  final StatusTone tone;
  final bool liveRegion;

  /// The tone's icon, except that a warning notice asks for attention (a triangle) where a
  /// warning status chip means "pending" (a clock).
  static IconData iconFor(StatusTone tone) => switch (tone) {
    StatusTone.warning => Icons.warning_amber_outlined,
    _ => tone.icon,
  };

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final color = tone.colorIn(palette);
    return Semantics(
      liveRegion: liveRegion,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: color),
          borderRadius: const BorderRadius.all(
            Radius.circular(CimhansRadius.card),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(CimhansSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(iconFor(tone), color: color),
              const SizedBox(width: CimhansSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (title != null) ...<Widget>[
                      Text(title!, style: textTheme.titleMedium),
                      const SizedBox(height: CimhansSpacing.xxs),
                    ],
                    Text(message, style: textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
