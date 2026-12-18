import 'package:material_ui/material_ui.dart';

const double _containerWidth = 18;
const double _withValuesAlpha = 0.2;
const double _matchedArtifactWithValuesAlpha = 0.5;
const double _borderRadiusCircularRadius = 4.0;
const double _columnSpacing = 6;

/// Widget for displaying matched artifacts.
///
/// Shows information about artifacts that match character definitions.
class MatchedArtifact extends StatelessWidget {
  const MatchedArtifact({
    super.key,
    required this.characterFound,
    required this.characterCorrected,
    required this.characterExpected,
    required this.showCorrectionRow,
  });
  final String characterCorrected;
  final String characterExpected;
  final String characterFound;
  final bool showCorrectionRow;
  @override
  Widget build(BuildContext context) {
    const TextStyle style = TextStyle(fontSize: 20, fontFamily: 'Courier');

    final TextStyle styleExpected = style.copyWith(color: Colors.white);

    final TextStyle styleMatching = style.copyWith(
      color: Colors.lightGreen.shade400,
    );

    final TextStyle styleNoMatch = style.copyWith(color: Colors.red);

    final TextStyle styleCorrected = style.copyWith(color: Colors.orange);

    final String endResultChar = showCorrectionRow
        ? characterCorrected
        : characterFound;

    return Container(
      margin: const EdgeInsets.all(1),
      width: _containerWidth,
      decoration: BoxDecoration(
        border: Border.all(
          color: characterExpected == endResultChar
              ? Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: _withValuesAlpha)
              : Colors.orange.withValues(
                  alpha: _matchedArtifactWithValuesAlpha,
                ),
          width: 1.0,
        ),
        borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: _columnSpacing,
        children: [
          // As Found
          Text(
            characterFound,
            style: characterExpected == characterFound
                ? styleMatching
                : styleNoMatch,
          ),
          if (showCorrectionRow)
            // Spell checked
            Text(
              characterCorrected,
              style: characterExpected == characterFound
                  ? styleMatching
                  : styleCorrected,
            ),
          // Expected vs final result
          Text(
            characterExpected,
            style: characterExpected == endResultChar
                ? styleExpected
                : styleNoMatch,
          ),
        ],
      ),
    );
  }
}
