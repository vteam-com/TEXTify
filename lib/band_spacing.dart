/// This library is part of the Textify package.
/// Re-decides the word spaces of a recognized line where its glyphs sit on a
/// fixed pitch: monospace lines and runs of tabular digits.
///
/// Space detection measures the blank between glyph edges, before the glyphs
/// are known. On a fixed pitch every glyph owns a slot of the same width, so
/// a narrow glyph (`.` in a monospace font, `1` among tabular digits) is
/// framed by blanks as wide as a word space and gets read as one.
///
/// On a monospace line, slot centres stay one pitch apart whatever the glyph
/// widths, and a word space adds a whole slot: centre distance, not edge gap,
/// tells the two apart. Among tabular digits in proportional text, a digit
/// narrower than the others leaves its unused slot width as blank on its
/// sides: taken off the gap, what remains must still be a word space.
library;

import 'package:textify/band.dart';
import 'package:textify/char_utils.dart';

/// Adjacent slots are at most this many pitches apart, centre to centre.
const double _slotPitchRatio = 1.25;

/// A word space on a monospace line adds a whole slot (two pitches); half a
/// slot more than one pitch marks it.
const double _monospaceSpacedPitchRatio = 1.5;

/// Centre distances of adjacent slots on a monospace line spread over at
/// most this fraction of the pitch.
const double _monospaceMaxPitchSpread = 0.2;

/// On a monospace line, glyph widths vary while slot centres do not: edge
/// gaps must spread at least this many times wider than centre distances.
/// Proportional capitals of similar widths spread both about equally.
const double _monospaceMinGapSpreadRatio = 2.0;

/// Narrow glyphs give a monospace line away by the blank around them: edge
/// gaps must spread over at least this fraction of the pitch. Glyphs of
/// nearly equal widths leave only pixel noise, which proves nothing.
const double _monospaceMinGapSpread = 0.25;

/// Fewer adjacent slots than this cannot show a monospace line.
const int _monospaceMinSlotPairs = 4;

/// Fewer digits than this cannot show the width of a digit slot.
const int _tabularMinDigits = 2;

const int _half = 2;

/// Two neighbouring glyphs of a line and the spaces found between them.
class _GlyphPair {
  _GlyphPair(this.left, this.right, this.spaces);

  final Artifact left;
  final Artifact right;

  /// Space artifacts between [left] and [right], in line order.
  final List<Artifact> spaces;

  /// Index of [right] in the band's artifacts.
  int rightIndex = 0;

  /// Horizontal distance between the centres of [left] and [right].
  double get centerDistance =>
      (right.rectFound.left + right.rectFound.right) / _half -
      (left.rectFound.left + left.rectFound.right) / _half;

  /// Blank columns between the edges of [left] and [right].
  int get gap => right.rectFound.left - left.rectFound.right;

  bool get isDigitPair =>
      isDigit(left.matchingCharacter) && isDigit(right.matchingCharacter);
}

/// Adds or removes spaces in [band] where its glyphs sit on a fixed pitch.
///
/// On a monospace line a space is kept exactly where two glyphs are more
/// than one slot apart. Elsewhere, a space between two digits is dropped
/// when, once the blank left by a digit narrower than the line's digits is
/// taken off (half on each of its sides), the gap is narrower than the
/// band's [Band.wordGapThreshold]. The band is packed again when its spaces
/// change.
///
/// Returns true when a space was added or removed.
bool reconcileFixedPitchSpaces(final Band band) {
  final List<_GlyphPair> pairs = _glyphPairs(band);
  if (pairs.isEmpty) {
    return false;
  }

  final List<Artifact> spacesToRemove = <Artifact>[];
  final List<_GlyphPair> pairsToSpace = <_GlyphPair>[];

  final double? pitch = monospacePitch(
    pairs.map((p) => p.centerDistance).toList(),
    pairs.map((p) => p.gap).toList(),
  );
  if (pitch != null) {
    for (final _GlyphPair pair in pairs) {
      final bool spaced =
          pair.centerDistance >= pitch * _monospaceSpacedPitchRatio;
      if (!spaced) {
        spacesToRemove.addAll(pair.spaces);
      } else if (pair.spaces.isEmpty) {
        pairsToSpace.add(pair);
      }
    }
  } else {
    final int? digitWidth = _tabularDigitWidth(pairs);
    if (digitWidth != null && band.wordGapThreshold > 0) {
      for (final _GlyphPair pair in pairs) {
        if (pair.spaces.isEmpty || !pair.isDigitPair) {
          continue;
        }
        final double slack =
            (_slotSlack(pair.left, digitWidth) +
                _slotSlack(pair.right, digitWidth)) /
            _half;
        if (pair.gap - slack < band.wordGapThreshold) {
          spacesToRemove.addAll(pair.spaces);
        }
      }
    }
  }

  if (spacesToRemove.isEmpty && pairsToSpace.isEmpty) {
    return false;
  }

  // Insert from the right so earlier indices stay valid.
  for (final _GlyphPair pair in pairsToSpace.reversed) {
    band.insertSpaceAt(pair.rightIndex);
  }
  final Set<Artifact> removed = spacesToRemove.toSet();
  band.artifacts.removeWhere(removed.contains);
  band.clearStats();
  band.packArtifactLeftToRight();
  return true;
}

/// Returns the slot pitch of a monospace line, or null when the line is not
/// shown to be monospace.
///
/// [centerDistances] and [gaps] describe each pair of neighbouring glyphs,
/// spaced or not. The pitch is their median centre distance; pairs within
/// [_slotPitchRatio] pitches of each other sit in adjacent slots. The line is
/// monospace when those slot centres stay close to the pitch while their
/// edge gaps spread much wider, over a good part of a slot: glyphs of
/// different widths in equal slots.
double? monospacePitch(
  final List<double> centerDistances,
  final List<int> gaps,
) {
  if (centerDistances.length < _monospaceMinSlotPairs) {
    return null;
  }
  final double pitch = _median(centerDistances);
  if (pitch <= 0) {
    return null;
  }

  double minCenter = double.infinity;
  double maxCenter = double.negativeInfinity;
  int minGap = 0;
  int maxGap = 0;
  int slotPairs = 0;
  for (int i = 0; i < centerDistances.length; i++) {
    final double distance = centerDistances[i];
    if (distance > pitch * _slotPitchRatio) {
      continue;
    }
    final int gap = gaps[i];
    if (slotPairs == 0) {
      minGap = gap;
      maxGap = gap;
    }
    slotPairs++;
    minCenter = distance < minCenter ? distance : minCenter;
    maxCenter = distance > maxCenter ? distance : maxCenter;
    minGap = gap < minGap ? gap : minGap;
    maxGap = gap > maxGap ? gap : maxGap;
  }
  if (slotPairs < _monospaceMinSlotPairs) {
    return null;
  }

  final double centerSpread = maxCenter - minCenter;
  final int gapSpread = maxGap - minGap;
  if (centerSpread > pitch * _monospaceMaxPitchSpread) {
    return null;
  }
  if (gapSpread < centerSpread * _monospaceMinGapSpreadRatio ||
      gapSpread < pitch * _monospaceMinGapSpread) {
    return null;
  }
  return pitch;
}

/// Returns the width of a digit slot on the line, the median width of its
/// digits, or null when it has too few digits.
int? _tabularDigitWidth(final List<_GlyphPair> pairs) {
  final Set<Artifact> digits = <Artifact>{
    for (final _GlyphPair pair in pairs) ...<Artifact>[pair.left, pair.right],
  }..removeWhere((artifact) => !isDigit(artifact.matchingCharacter));
  if (digits.length < _tabularMinDigits) {
    return null;
  }
  final List<int> widths =
      digits.map((artifact) => artifact.rectFound.width).toList()..sort();
  return widths[widths.length ~/ _half];
}

/// Columns of a [digitWidth] slot left blank by [artifact].
int _slotSlack(final Artifact artifact, final int digitWidth) {
  final int slack = digitWidth - artifact.rectFound.width;
  return slack > 0 ? slack : 0;
}

/// Lists neighbouring glyphs of [band] with the spaces between them.
List<_GlyphPair> _glyphPairs(final Band band) {
  final List<_GlyphPair> pairs = <_GlyphPair>[];
  Artifact? previous;
  List<Artifact> spaces = <Artifact>[];
  for (int i = 0; i < band.artifacts.length; i++) {
    final Artifact artifact = band.artifacts[i];
    if (artifact.matchingCharacter == ' ') {
      spaces.add(artifact);
      continue;
    }
    if (artifact.matchingCharacter.isEmpty) {
      continue;
    }
    if (previous != null) {
      pairs.add(_GlyphPair(previous, artifact, spaces)..rightIndex = i);
    }
    previous = artifact;
    spaces = <Artifact>[];
  }
  return pairs;
}

double _median(final List<double> values) {
  final List<double> sorted = List<double>.from(values)..sort();
  return sorted[sorted.length ~/ _half];
}
