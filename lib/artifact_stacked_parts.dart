/// This library is part of the Textify package.
/// Provides stacked-part analysis: glyphs made of pieces separated by fully
/// empty rows (for example the two dots of a colon, or the dot and stem of
/// an `i`).
library;

import 'package:textify/artifact.dart';

/// A run of consecutive rows that contain ink, from [start] (inclusive) to
/// [end] (exclusive).
class RowSpan {
  /// Creates a span covering rows [start] up to, but excluding, [end].
  const RowSpan(this.start, this.end);

  /// First row of the span.
  final int start;

  /// Row just past the last row of the span.
  final int end;

  /// Number of rows in the span.
  int get height => end - start;
}

/// Minimum number of stacked parts for a glyph to count as multi-part.
const int stackedPartsMinimum = 2;

/// Minimum share of a multi-part glyph's height that its parts must cover.
///
/// The pieces of a real stacked glyph (`:`, `i`, `!`, `=`) are about as tall
/// as the space between them or taller. Specks far apart, such as the corners
/// left over when a glyph is cut into columns, fall well below this share.
const double stackedPartsMinInkFraction = 0.3;

/// Largest share of a multi-part glyph's height its smallest part may take.
///
/// Stacked glyphs are built from a small piece (the dots of `:`, `;`, `!`,
/// `i`, the bars of `=`); a letter cut in two by a lost thin stroke leaves
/// two pieces each about half the glyph's height, and is not one.
const double stackedPartsMaxSmallestFraction = 0.4;

/// Spans cached per template matrix. Templates are replaced, never edited in
/// place (see `CharacterDefinitions.upsertTemplate`), so entries stay valid.
final Expando<List<RowSpan>> _templateSpansCache = Expando<List<RowSpan>>();

/// Returns the ink row spans of [artifact], top to bottom.
///
/// Spans are separated by rows that contain no ink at all, so a glyph whose
/// pieces never share a row (`:`, `;`, `i`, `!`, `=`) yields one span per
/// piece, while a connected glyph yields a single span.
List<RowSpan> _stackedPartSpans(final Artifact artifact) {
  final List<RowSpan> spans = <RowSpan>[];
  int spanStart = -1;
  for (int y = 0; y < artifact.rows; y++) {
    final bool rowHasInk = _rowHasInk(artifact, y);
    if (rowHasInk && spanStart < 0) {
      spanStart = y;
    } else if (!rowHasInk && spanStart >= 0) {
      spans.add(RowSpan(spanStart, y));
      spanStart = -1;
    }
  }
  if (spanStart >= 0) {
    spans.add(RowSpan(spanStart, artifact.rows));
  }
  return spans;
}

bool _rowHasInk(final Artifact artifact, final int y) {
  for (int x = 0; x < artifact.cols; x++) {
    if (artifact.cellGet(x, y)) {
      return true;
    }
  }
  return false;
}

/// Returns true when [spans] describe a plausible multi-part glyph.
///
/// There must be at least [stackedPartsMinimum] parts, together covering at
/// least [stackedPartsMinInkFraction] of the glyph's height, and the smallest
/// may take at most [stackedPartsMaxSmallestFraction] of it.
bool isStackedGlyphLayout(final List<RowSpan> spans) {
  if (spans.length < stackedPartsMinimum) {
    return false;
  }
  final int inkRows = spans.fold(0, (sum, span) => sum + span.height);
  final int glyphRows = spans.last.end - spans.first.start;
  final int smallestPart = spans
      .map((span) => span.height)
      .reduce((a, b) => a < b ? a : b);
  return inkRows >= glyphRows * stackedPartsMinInkFraction &&
      smallestPart <= glyphRows * stackedPartsMaxSmallestFraction;
}

/// Compares the relative heights of two stacked-part layouts.
///
/// Each part's height is taken as a fraction of the total ink height, so the
/// gaps between parts (which vary with rendering size and blur) do not count.
/// Returns 1.0 for identical proportions, down to 0.0 for disjoint ones, and
/// 0.0 when the part counts differ.
double stackedPartProfileSimilarity(
  final List<RowSpan> a,
  final List<RowSpan> b,
) {
  if (a.isEmpty || a.length != b.length) {
    return 0;
  }
  final int inkA = a.fold(0, (sum, span) => sum + span.height);
  final int inkB = b.fold(0, (sum, span) => sum + span.height);
  if (inkA == 0 || inkB == 0) {
    return 0;
  }
  double distance = 0;
  for (int i = 0; i < a.length; i++) {
    distance += (a[i].height / inkA - b[i].height / inkB).abs();
  }
  // The L1 distance between two distributions is at most 2.
  return 1 - distance / 2;
}

/// Extension that adds stacked-part analysis to [Artifact].
extension ArtifactStackedPartsExt on Artifact {
  /// Returns the ink row spans of this artifact, top to bottom.
  List<RowSpan> stackedPartSpans() => _stackedPartSpans(this);

  /// Same as [stackedPartSpans], cached for immutable template matrices.
  List<RowSpan> templateStackedPartSpans() =>
      _templateSpansCache[this] ??= _stackedPartSpans(this);

  /// Returns a copy whose parts are resampled vertically onto [target].
  ///
  /// Part `i` of [source] (rows of this artifact) is stretched to fill row
  /// span `i` of [target]; rows outside [target] are left empty and columns
  /// are unchanged. This lines up each piece of a multi-part glyph with the
  /// matching piece of a template, so pixel comparison measures the shape of
  /// the pieces rather than the size of the gaps between them.
  Artifact alignStackedParts(
    final List<RowSpan> source,
    final List<RowSpan> target,
  ) {
    final Artifact aligned = Artifact(cols, rows);
    final int count = source.length < target.length
        ? source.length
        : target.length;
    for (int part = 0; part < count; part++) {
      final RowSpan from = source[part];
      final RowSpan to = target[part];
      if (from.height <= 0 || to.height <= 0) {
        continue;
      }
      for (int y = to.start; y < to.end && y < rows; y++) {
        final int sourceY =
            from.start + ((y - to.start) * from.height) ~/ to.height;
        for (int x = 0; x < cols; x++) {
          if (cellGet(x, sourceY)) {
            aligned.cellSet(x, y, true);
          }
        }
      }
    }
    return aligned;
  }
}
