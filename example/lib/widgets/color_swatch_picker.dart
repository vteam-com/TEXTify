import 'package:material_ui/material_ui.dart';

const double _swatchSize = 36;
const double _swatchSpacing = 8;
const double _borderWidthSelected = 3;
const double _borderWidth = 1;

/// The colors offered by [ColorSwatchPicker]: grayscale first, then a few hues.
final List<Color> colorSwatchPickerColors = [
  Colors.white,
  Colors.grey.shade300,
  Colors.grey,
  Colors.grey.shade700,
  Colors.black,
  Colors.red,
  Colors.orange,
  Colors.yellow,
  Colors.green,
  Colors.blue,
  Colors.indigo,
  Colors.purple,
];

/// A very basic color picker: a wrap of tappable color swatches.
///
/// The swatch matching [selectedColor] is outlined. Tapping a swatch calls
/// [onColorSelected] with its color.
class ColorSwatchPicker extends StatelessWidget {
  /// Creates a swatch picker highlighting [selectedColor].
  const ColorSwatchPicker({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  /// Called with the color of the tapped swatch.
  final ValueChanged<Color> onColorSelected;

  /// The currently selected color, outlined when it is one of the swatches.
  final Color selectedColor;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: _swatchSpacing,
      runSpacing: _swatchSpacing,
      children: colorSwatchPickerColors.map(_buildSwatch).toList(),
    );
  }

  /// Builds one tappable swatch for [color].
  Widget _buildSwatch(Color color) {
    final bool isSelected = color.toARGB32() == selectedColor.toARGB32();
    return GestureDetector(
      onTap: () => onColorSelected(color),
      child: Container(
        width: _swatchSize,
        height: _swatchSize,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(
            color: isSelected ? Colors.blueAccent : Colors.grey,
            width: isSelected ? _borderWidthSelected : _borderWidth,
          ),
        ),
      ),
    );
  }
}
