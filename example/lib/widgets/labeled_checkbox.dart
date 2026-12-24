import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// A checkbox followed by its [label], on one line; tapping either toggles
/// it, and hovering shows [tooltip].
class LabeledCheckbox extends StatelessWidget {
  /// Creates a labelled checkbox showing [value].
  const LabeledCheckbox({
    super.key,
    required this.label,
    required this.tooltip,
    required this.value,
    required this.onChanged,
  });

  /// The text after the checkbox.
  final String label;

  /// Called with the new value when the checkbox or its label is tapped.
  final ValueChanged<bool> onChanged;

  /// What the setting does.
  final String tooltip;

  /// Whether the checkbox is checked.
  final bool value;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(kBorderRadius),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.only(right: kPadding),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: value,
                onChanged: (bool? checked) => onChanged(checked ?? false),
              ),
              Text(label, maxLines: 1, softWrap: false),
            ],
          ),
        ),
      ),
    );
  }
}
