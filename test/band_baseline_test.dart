import 'package:flutter_test/flutter_test.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/artifact_splitting.dart';
import 'package:textify/band.dart';
import 'package:textify/band_baseline.dart';
import 'package:textify/models/int_rect.dart';

/// Builds a 4-column, [rows]-tall cell with ink on rows [top] to [bottom).
Artifact _cell(int top, int bottom, {int rows = 30}) {
  final Artifact artifact = Artifact(4, rows);
  for (int y = top; y < bottom; y++) {
    for (int x = 0; x < 4; x++) {
      artifact.cellSet(x, y, true);
    }
  }
  return artifact;
}

void main() {
  group('estimateBaselineRow', () {
    test('ignores descenders, punctuation and spaces', () {
      final int? baseline = estimateBaselineRow([
        _cell(2, 24), // capital
        _cell(10, 24), // lowercase
        _cell(10, 30), // descender
        _cell(2, 24), // capital
        _cell(14, 16), // dash: punctuation
        Artifact(4, 30), // space
      ]);
      expect(baseline, 24);
    });

    test('takes the lower median of an even count', () {
      expect(estimateBaselineRow([_cell(2, 24), _cell(10, 30)]), 24);
    });

    test('is unknown with fewer than $baselineMinimumGlyphs glyphs', () {
      expect(estimateBaselineRow([_cell(2, 24), _cell(14, 16)]), isNull);
      expect(estimateBaselineRow([]), isNull);
    });
  });

  group('Band.padVerticallyArtifactToMatchTheBand', () {
    test('records the baseline row on every artifact', () {
      final Band band = Band();
      // Located at y=10 (capital) and y=18 (dot); the band spans y=10..40.
      final Artifact capital = _cell(0, 22, rows: 22)
        ..setBothLocation(const IntOffset(0, 10));
      final Artifact lowercase = _cell(0, 14, rows: 14)
        ..setBothLocation(const IntOffset(6, 18));
      final Artifact descender = _cell(0, 22, rows: 22)
        ..setBothLocation(const IntOffset(12, 18));
      final Artifact dot = _cell(0, 3, rows: 3)
        ..setBothLocation(const IntOffset(18, 29));
      for (final Artifact artifact in [capital, lowercase, descender, dot]) {
        band.addArtifact(artifact);
      }

      band.padVerticallyArtifactToMatchTheBand();

      for (final Artifact artifact in band.artifacts) {
        expect(artifact.rows, 30);
        expect(artifact.baselineRow, 22);
      }
    });
  });

  group('matchingFrame', () {
    test('cuts punctuation off below the baseline', () {
      final Artifact dot = _cell(18, 22)..baselineRow = 22;
      final Artifact framed = dot.matchingFrame();
      expect(framed.rows, 22);
      expect(framed.getContentRect().top, 18);
      expect(framed.getContentRect().bottom, 22);
    });

    test('keeps the part of a mark that hangs below the baseline', () {
      final Artifact comma = _cell(18, 26)..baselineRow = 22;
      expect(comma.matchingFrame().rows, 26);
    });

    test('leaves other artifacts unchanged', () {
      final Artifact letter = _cell(2, 24)..baselineRow = 22;
      expect(identical(letter.matchingFrame(), letter), isTrue);

      final Artifact unknownBaseline = _cell(18, 22);
      expect(identical(unknownBaseline.matchingFrame(), unknownBaseline), true);

      final Artifact baselineAtBottom = _cell(18, 22)..baselineRow = 30;
      expect(
        identical(baselineAtBottom.matchingFrame(), baselineAtBottom),
        isTrue,
      );
    });
  });

  group('createMatchingMatrix', () {
    test('keeps punctuation in place even when its frame makes it tall', () {
      // 8 of 21 rows is punctuation; cut to 20 rows it reaches 40% and would
      // otherwise be trimmed and stretched to the full matrix height.
      final Artifact comma = _cell(12, 20, rows: 21)..baselineRow = 16;
      expect(comma.matchingFrame().isPunctuation(), isFalse);

      final IntRect content = comma
          .createMatchingMatrix(40, 60)
          .getContentRect();
      expect(content.top, greaterThan(20));
      expect(content.bottom, lessThan(60));
    });

    test('stretches glyphs that are not punctuation', () {
      final Artifact letter = _cell(2, 24)..baselineRow = 22;
      final IntRect content = letter
          .createMatchingMatrix(40, 60)
          .getContentRect();
      expect(content.height, greaterThan(50));
    });
  });

  group('descendsBelowBaseline', () {
    test('needs ink clearly below a known baseline', () {
      // Baseline at row 20: 10% of it is the overshoot allowance.
      expect(descendsBelowBaseline(_cell(14, 24)..baselineRow = 20), isTrue);
      expect(descendsBelowBaseline(_cell(14, 21)..baselineRow = 20), isFalse);
      expect(descendsBelowBaseline(_cell(14, 20)..baselineRow = 20), isFalse);
      expect(descendsBelowBaseline(_cell(14, 24)), isFalse);
      expect(descendsBelowBaseline(Artifact(4, 30)..baselineRow = 20), false);
    });

    test('ignores a one-row overshoot in small text', () {
      // Baseline at row 8: one row is more than 10% of it, but not 2 rows.
      expect(
        descendsBelowBaseline(_cell(6, 9, rows: 12)..baselineRow = 8),
        isFalse,
      );
      expect(
        descendsBelowBaseline(_cell(6, 10, rows: 12)..baselineRow = 8),
        isTrue,
      );
    });
  });

  test('copies and split pieces keep the baseline row', () {
    final Artifact source = _cell(2, 24)..baselineRow = 22;
    expect(Artifact.fromMatrix(source).baselineRow, 22);
    for (final Artifact piece in splitArtifactByColumns(source, [2])) {
      expect(piece.baselineRow, 22);
    }
  });
}
