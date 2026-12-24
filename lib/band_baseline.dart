/// This library is part of the Textify package.
/// Estimates a text line's baseline from the glyphs padded to its height.
library;

import 'package:textify/artifact.dart';

/// Fewest full-height glyphs needed to trust a baseline estimate.
const int baselineMinimumGlyphs = 2;

/// How far below the baseline, as a fraction of the height above it, ink
/// must reach to count as descending: round glyphs overshoot the baseline
/// by a row or so.
const double descentMinimumRatio = 0.1;

/// Fewest rows below the baseline that count as descending, whatever the
/// text size: in small text one anti-aliased row of overshoot is already
/// more than [descentMinimumRatio] of the height.
const int descentMinimumRows = 2;

/// Returns the row just below the baseline of a line whose [artifacts] all
/// start at the line's top edge, or null when too few glyphs reach it.
///
/// The baseline is the median bottom of the glyphs that are not punctuation:
/// descenders (`g`, `p`, `y`) are a minority in text, and punctuation marks
/// (`-`, `'`) sit anywhere in the line, so neither moves the median.
int? estimateBaselineRow(final List<Artifact> artifacts) {
  final List<int> bottoms = [];
  for (final Artifact artifact in artifacts) {
    if (artifact.isEmpty || artifact.isPunctuation()) {
      continue;
    }
    bottoms.add(artifact.getContentRect().bottom);
  }
  if (bottoms.length < baselineMinimumGlyphs) {
    return null;
  }
  bottoms.sort();
  // Lower median: with an even count, a descender never sets the baseline.
  return bottoms[(bottoms.length - 1) ~/ 2];
}

/// Whether [artifact]'s ink reaches clearly below its [Artifact.baselineRow].
///
/// A comma's tail does; a period, which sits on the baseline, does not.
/// False when the baseline is unknown.
bool descendsBelowBaseline(final Artifact artifact) {
  final int? baseline = artifact.baselineRow;
  if (baseline == null || artifact.isEmpty) {
    return false;
  }
  final int descent = artifact.getContentRect().bottom - baseline;
  return descent >= descentMinimumRows &&
      descent > baseline * descentMinimumRatio;
}
