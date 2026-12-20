import 'package:material_ui/material_ui.dart';

const double _sizedBoxWidth = 220;

/// Builds the toolbar for the OCR results panel.
///
/// Returns a [Row] containing a [CheckboxListTile] that enables or disables
/// dictionary correction.
///
/// Parameters:
///   - `applyDictionary`: The current state of the dictionary checkbox.
///   - `onApplyDictionaryToggled`: Called with the new value when toggled.
Widget panelStep4toolbar(
  bool applyDictionary,
  void Function(bool) onApplyDictionaryToggled,
) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.start,
    children: [
      SizedBox(
        width: _sizedBoxWidth,
        child: CheckboxListTile(
          title: const Text('Apply Dictionary'),
          value: applyDictionary,
          onChanged: (bool? value) {
            onApplyDictionaryToggled(value!);
          },
        ),
      ),
    ],
  );
}
