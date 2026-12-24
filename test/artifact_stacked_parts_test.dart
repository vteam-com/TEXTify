import 'package:flutter_test/flutter_test.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_serialize.dart';
import 'package:textify/artifact_stacked_parts.dart';

void main() {
  group('stacked parts', () {
    final Artifact colon = Artifact.fromAsciiDefinition(const [
      '...',
      '###',
      '###',
      '...',
      '...',
      '###',
      '###',
    ]);

    test('splits ink rows at fully empty rows', () {
      final List<RowSpan> spans = colon.stackedPartSpans();
      expect(spans.map((s) => [s.start, s.end]), [
        [1, 3],
        [5, 7],
      ]);
      expect(spans.first.height, 2);
    });

    test('a connected glyph has one part and an empty one none', () {
      final Artifact bar = Artifact.fromAsciiDefinition(const ['#', '#', '#']);
      expect(bar.stackedPartSpans().length, 1);
      expect(Artifact(2, 2).stackedPartSpans(), isEmpty);
    });

    test('caches template spans per matrix', () {
      expect(
        identical(
          colon.templateStackedPartSpans(),
          colon.templateStackedPartSpans(),
        ),
        isTrue,
      );
    });

    test('accepts substantial stacked parts and rejects far-apart specks', () {
      expect(isStackedGlyphLayout(colon.stackedPartSpans()), isTrue);
      expect(isStackedGlyphLayout(const [RowSpan(0, 5)]), isFalse);
      // Two specks 3 rows tall in total, spread over 15 rows.
      expect(
        isStackedGlyphLayout(const [RowSpan(0, 2), RowSpan(14, 15)]),
        isFalse,
      );
      // A letter cut in two by a lost stroke: two halves, none of them small.
      expect(
        isStackedGlyphLayout(const [RowSpan(0, 9), RowSpan(10, 20)]),
        isFalse,
      );
      // `=`: two bars of 4 rows around a 2-row gap.
      expect(
        isStackedGlyphLayout(const [RowSpan(0, 4), RowSpan(6, 10)]),
        isTrue,
      );
    });

    test('profile similarity compares relative part heights', () {
      const List<RowSpan> even = [RowSpan(0, 4), RowSpan(8, 12)];
      const List<RowSpan> evenLarger = [RowSpan(0, 10), RowSpan(30, 40)];
      const List<RowSpan> topHeavy = [RowSpan(0, 9), RowSpan(10, 12)];
      expect(stackedPartProfileSimilarity(even, evenLarger), 1.0);
      expect(stackedPartProfileSimilarity(even, topHeavy), lessThan(0.8));
      expect(stackedPartProfileSimilarity(even, const [RowSpan(0, 4)]), 0);
      expect(stackedPartProfileSimilarity(const [], const []), 0);
      expect(
        stackedPartProfileSimilarity(
          const [RowSpan(0, 0)],
          const [RowSpan(0, 1)],
        ),
        0,
      );
    });

    test('aligns each part onto the matching target span', () {
      final Artifact aligned = colon.alignStackedParts(
        colon.stackedPartSpans(),
        [const RowSpan(0, 1), const RowSpan(3, 7)],
      );
      expect(aligned.toText(onChar: '#'), '###\n...\n...\n###\n###\n###\n###');
    });

    test('alignment only maps parts present in both layouts', () {
      final Artifact aligned = colon.alignStackedParts(
        colon.stackedPartSpans(),
        const [RowSpan(0, 2)],
      );
      expect(aligned.toText(), '###\n###\n...\n...\n...\n...\n...');
    });

    test('alignment skips empty spans', () {
      final Artifact aligned = colon.alignStackedParts(
        const [RowSpan(1, 1), RowSpan(5, 7)],
        const [RowSpan(0, 2), RowSpan(4, 4)],
      );
      expect(aligned.isEmpty, isTrue);
    });
  });
}
