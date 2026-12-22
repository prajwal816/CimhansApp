import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A text field whose label is always visible above the input (it is also the field's
/// accessible name), with helper text and an error shown as text plus an icon.
class LabeledTextField extends StatelessWidget {
  const LabeledTextField({
    super.key,
    required this.label,
    this.controller,
    this.helperText,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.obscureText = false,
    this.autofillHints,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController? controller;
  final String? helperText;

  /// When set, the field shows this error. Pass null when the value is valid.
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;

  /// Called when the person presses Enter or the keyboard's action key.
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final hasError = errorText != null;
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofillHints: autofillHints,
      maxLines: obscureText ? 1 : maxLines,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        errorText: errorText,
        // The error text says what is wrong; the icon repeats it for people who scan by shape.
        suffixIcon: hasError
            ? Icon(Icons.error_outline, color: palette.error)
            : null,
      ),
    );
  }
}
