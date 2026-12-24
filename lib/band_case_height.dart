/// This library is part of the Textify package.
/// Decides the case of letters whose upper and lower case share a shape
/// (`s`/`S`, `o`/`O`, ...) from their height within the text line.
library;

import 'package:textify/band.dart';
import 'package:textify/char_utils.dart';

/// Letters whose lowercase form is a smaller copy of the uppercase form.
///
/// Template matching normalizes glyph size away, so it cannot tell these
/// apart; only the glyph's height in the line can.
const Set<String> _caseTwinLetters = {'c', 'o', 's', 'u', 'v', 'w', 'x', 'z'};

/// Lowercase letters with no ascender or descender: their height is the
/// line's x-height.
const Set<String> _xHeightReferenceLetters = {'a', 'e', 'm', 'n', 'r'};

/// Lowercase letters with an ascender: about as tall as capitals.
const Set<String> _ascenderReferenceLetters = {'b', 'd', 'f', 'h', 'k', 'l'};

/// The x-height must be clearly shorter than the cap height to be trusted.
const double _xHeightMaxCapHeightRatio = 0.85;

/// Re-cases shape-twin letters in [band] by comparing their height with the
/// line's x-height and cap height.
///
/// Both references come from letters whose case is not in doubt: x-height
/// from short lowercase letters, cap height from capitals, digits and
/// ascender letters. Nothing changes unless the line has both and they are
/// clearly different. A twin closer to the x-height becomes lowercase, one
/// closer to the cap height becomes uppercase, unless [supportedCharacters]
/// is not empty and leaves that case out.
void refineCaseTwinsByHeight(
  final Band band, {
  final String supportedCharacters = '',
}) {
  final List<int> xHeights = <int>[];
  final List<int> capHeights = <int>[];
  for (final Artifact artifact in band.artifacts) {
    final String character = artifact.matchingCharacter;
    final int height = artifact.getContentRect().height;
    if (character.length != 1 || height <= 0) {
      continue;
    }
    if (_xHeightReferenceLetters.contains(character)) {
      xHeights.add(height);
    } else if (_isCapHeightReference(character)) {
      capHeights.add(height);
    }
  }
  if (xHeights.isEmpty || capHeights.isEmpty) {
    return;
  }

  final double xHeight = _median(xHeights);
  final double capHeight = _median(capHeights);
  if (xHeight > capHeight * _xHeightMaxCapHeightRatio) {
    return;
  }

  final double midpoint = (xHeight + capHeight) / 2;
  for (final Artifact artifact in band.artifacts) {
    final String character = artifact.matchingCharacter;
    if (!_caseTwinLetters.contains(character.toLowerCase())) {
      continue;
    }
    final String recased = artifact.getContentRect().height < midpoint
        ? character.toLowerCase()
        : character.toUpperCase();
    if (supportedCharacters.isEmpty || supportedCharacters.contains(recased)) {
      artifact.matchingCharacter = recased;
    }
  }
}

/// Returns true for characters as tall as capitals whose case is certain.
bool _isCapHeightReference(final String character) {
  if (isDigit(character) || _ascenderReferenceLetters.contains(character)) {
    return true;
  }
  return isUppercaseLetter(character) &&
      !_caseTwinLetters.contains(character.toLowerCase());
}

/// Returns the median of [values], which must not be empty.
double _median(final List<int> values) {
  final List<int> sorted = List<int>.of(values)..sort();
  final int middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle].toDouble()
      : (sorted[middle - 1] + sorted[middle]) / 2;
}
