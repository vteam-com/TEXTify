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

/// Glyph widths must vary over at least this fraction of the pitch for a
/// line to show whether its centre distances follow them. Nearly equal
/// widths prove nothing either way.
const double _monospaceMinWidthSpread = 0.15;

/// In proportional text a centre distance grows with the widths of the two
/// glyphs (slope 1: the gap between them stays put); on a monospace line it
/// stays at the pitch (slope 0). Halfway between tells them apart.
const double _monospaceMaxWidthSlope = 0.5;

/// Every glyph centre of a monospace line lies within this fraction of the
/// pitch from one regular grid; an asymmetric glyph (`j`, `(`) only moves
/// its own centre. A proportional word space, a fraction of a slot, shifts
/// every glyph after it off the grid.
const double _monospaceMaxGridError = 0.2;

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
  double get centerDistance => _center(right) - _center(left);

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

  final List<Artifact> glyphs = <Artifact>[
    pairs.first.left,
    for (final _GlyphPair pair in pairs) pair.right,
  ];
  final double? pitch = monospacePitch(
    glyphs.map(_center).toList(),
    glyphs.map((glyph) => glyph.rectFound.width).toList(),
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
/// [centers] and [widths] describe the line's glyphs from left to right.
/// Neighbours less than [_slotPitchRatio] median steps apart sit in adjacent
/// slots. The line is monospace when, over those neighbours, the centre
/// distance does not grow with the glyph widths, and when every centre lies
/// on one regular grid; the pitch is that grid's step.
double? monospacePitch(final List<double> centers, final List<int> widths) {
  if (centers.length <= _monospaceMinSlotPairs) {
    return null;
  }
  final List<double> steps = <double>[
    for (int i = 1; i < centers.length; i++) centers[i] - centers[i - 1],
  ];
  final double step = _median(steps);
  if (step <= 0) {
    return null;
  }

  final List<double> slotSteps = <double>[];
  final List<double> slotWidths = <double>[];
  for (int i = 1; i < centers.length; i++) {
    if (steps[i - 1] <= step * _slotPitchRatio) {
      slotSteps.add(steps[i - 1]);
      slotWidths.add((widths[i - 1] + widths[i]) / _half);
    }
  }
  if (slotSteps.length < _monospaceMinSlotPairs) {
    return null;
  }
  final List<double> sortedWidths = List<double>.from(slotWidths)..sort();
  if (sortedWidths.last - sortedWidths.first <
      step * _monospaceMinWidthSpread) {
    return null;
  }
  if (_slope(slotWidths, slotSteps) > _monospaceMaxWidthSlope) {
    return null;
  }

  // Number the slots, then fit one grid through all the centres.
  final List<double> slots = <double>[0];
  for (final double distance in steps) {
    final int slotCount = (distance / step).round();
    if (slotCount < 1) {
      return null;
    }
    slots.add(slots.last + slotCount);
  }
  final double pitch = _slope(slots, centers);
  final double origin = _mean(centers) - pitch * _mean(slots);
  for (int i = 0; i < centers.length; i++) {
    final double error = centers[i] - (origin + pitch * slots[i]);
    if (error.abs() > pitch * _monospaceMaxGridError) {
      return null;
    }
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

/// Horizontal centre of [artifact].
double _center(final Artifact artifact) =>
    (artifact.rectFound.left + artifact.rectFound.right) / _half;

/// Least-squares slope of [ys] over [xs], or 0 when [xs] do not vary.
double _slope(final List<double> xs, final List<double> ys) {
  final double meanX = _mean(xs);
  final double meanY = _mean(ys);
  double covariance = 0;
  double variance = 0;
  for (int i = 0; i < xs.length; i++) {
    covariance += (xs[i] - meanX) * (ys[i] - meanY);
    variance += (xs[i] - meanX) * (xs[i] - meanX);
  }
  return variance == 0 ? 0 : covariance / variance;
}

double _mean(final List<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

double _median(final List<double> values) {
  final List<double> sorted = List<double>.from(values)..sort();
  return sorted[sorted.length ~/ _half];
}
