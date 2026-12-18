import 'package:material_ui/material_ui.dart';

const double _sizedBoxWidth = 220;

Widget panelStep4toolbar(bool applyDictionary, Function(bool) onChanged) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.start,
    children: [
      SizedBox(
        width: _sizedBoxWidth,
        child: CheckboxListTile(
          title: const Text('Apply Dictionary'),
          value: applyDictionary,
          onChanged: (bool? value) {
            onChanged(value!);
          },
        ),
      ),
    ],
  );
}
