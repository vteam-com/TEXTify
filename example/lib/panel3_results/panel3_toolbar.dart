import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/labeled_checkbox.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// Toolbar of the OCR results panel: the dictionary correction switch, a
/// button copying the text found, and a [hint] about the content below.
class ResultsToolbar extends StatelessWidget {
  /// Creates the results toolbar.
  const ResultsToolbar({
    super.key,
    required this.applyDictionary,
    required this.onApplyDictionaryToggled,
    required this.onCopy,
    this.hint = '',
  });

  /// Whether dictionary correction is applied.
  final bool applyDictionary;

  /// Short help about the results shown below the toolbar.
  final String hint;

  /// Called with the new value when dictionary correction is toggled.
  final ValueChanged<bool> onApplyDictionaryToggled;

  /// Copies the text found; null disables the button (nothing to copy yet).
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: kSpacingLarge,
      children: [
        LabeledCheckbox(
          label: 'Apply Dictionary',
          tooltip:
              'Correct words against an English dictionary. Turn it off '
              'for text in other languages.',
          value: applyDictionary,
          onChanged: onApplyDictionaryToggled,
        ),
        OutlinedButton.icon(
          onPressed: onCopy,
          icon: const Icon(Icons.copy),
          label: const Text('Copy text'),
        ),
        Expanded(
          child: Text(
            hint,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: kCaptionFontSize,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
