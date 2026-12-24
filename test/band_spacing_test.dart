import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:textify/band.dart';
import 'package:textify/band_spacing.dart';
import 'package:textify/models/int_offset.dart';
import 'package:textify/textify.dart';

/// A recognized glyph [width] columns wide whose left edge is at [left].
Artifact _glyph(String character, int left, int width) {
  final Artifact artifact = Artifact(width, 20);
  artifact.matchingCharacter = character;
  artifact.locationFound = IntOffset(left, 0);
  return artifact;
}

/// A band of [glyphs] where `' '` entries become space artifacts placed in
/// the blank before the next glyph.
Band _band(List<Artifact> glyphs) {
  final Band band = Band();
  for (final Artifact artifact in glyphs) {
    band.addArtifact(artifact);
  }
  return band;
}

/// A space artifact sitting at [left]; its geometry does not matter.
Artifact _space(int left) => _glyph(' ', left, 2);

/// A glyph [width] wide centred in slot [slot] of a monospace line with a
/// 20-column pitch.
Artifact _mono(String character, int slot, int width) =>
    _glyph(character, slot * 20 + (20 - width) ~/ 2, width);

Future<List<String>> _rawBandTexts(String assetPath) async {
  final ui.Image image = await Textify.loadImageFromAssets(assetPath);
  final Textify textify = await Textify().init(
    pathToAssetsDefinition: 'assets/matrices.json',
  );
  await textify.getTextFromImage(image: image);
  return textify.bands.list.map((band) => band.getText()).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('monospacePitch', () {
    /// Centres of glyphs in [slots] of a 20-column pitch.
    List<double> onGrid(List<int> slots) =>
        slots.map((slot) => slot * 20.0 + 10).toList();

    test('finds the pitch of glyphs of mixed widths in equal slots', () {
      // A narrow glyph keeps its slot: its gaps widen, centres do not move.
      // Slot 5 is empty: a word space.
      expect(
        monospacePitch(onGrid([0, 1, 2, 3, 4, 6]), [6, 14, 4, 16, 10, 12]),
        closeTo(20, 1e-9),
      );
    });

    test('tolerates an asymmetric glyph off its slot centre', () {
      final List<double> centers = onGrid([0, 1, 2, 3, 4, 5]);
      centers[2] += 3;
      expect(monospacePitch(centers, [6, 14, 4, 16, 10, 12]), isNotNull);
    });

    test('rejects proportional capitals whose distances follow widths', () {
      // A constant 4-column gap: each centre distance grows with the widths.
      const List<int> widths = [10, 20, 12, 22, 14, 18];
      final List<double> centers = <double>[];
      double left = 0;
      for (final int width in widths) {
        centers.add(left + width / 2);
        left += width + 4;
      }
      expect(monospacePitch(centers, widths), isNull);
    });

    test('rejects glyphs too alike in width to show slots', () {
      expect(
        monospacePitch(onGrid([0, 1, 2, 3, 4, 5]), [10, 10, 11, 10, 11, 10]),
        isNull,
      );
    });

    test('rejects centres that drift off one grid', () {
      // Wide glyphs 20 apart, then narrow ones 24 apart: each step is one
      // slot, but no single pitch fits them all.
      final List<double> centers = <double>[
        for (int i = 0; i < 6; i++) 10.0 + 20 * i,
        for (int i = 1; i <= 6; i++) 110.0 + 24 * i,
      ];
      final List<int> widths = <int>[
        for (int i = 0; i < 6; i++) 16,
        for (int i = 0; i < 6; i++) 6,
      ];
      expect(monospacePitch(centers, widths), isNull);
    });

    test('needs enough adjacent slots', () {
      expect(monospacePitch(onGrid([0, 1, 2, 3]), [3, 9, 3, 9]), isNull);
      expect(monospacePitch(onGrid([0, 1, 2, 3, 8]), [3, 9, 3, 9, 3]), isNull);
    });

    test('rejects overlapping glyphs', () {
      expect(monospacePitch([0, 0, 0, 0, 0], [4, 2, 4, 2, 4]), isNull);
      // Two glyphs a fraction of a slot apart cannot each own a slot.
      expect(
        monospacePitch(
          <double>[10, 30, 50, 70, 90, 92],
          [6, 14, 4, 16, 10, 30],
        ),
        isNull,
      );
    });
  });

  group('reconcileFixedPitchSpaces', () {
    test('drops spaces beside a narrow glyph on a monospace line', () {
      final Band band = _band([
        _mono('T', 0, 14),
        _mono('O', 1, 14),
        _mono('T', 2, 14),
        _mono('A', 3, 16),
        _mono('L', 4, 12),
        _space(100),
        _mono('5', 6, 14),
        _mono('7', 7, 14),
        _space(158),
        _mono('.', 8, 4),
        _space(176),
        _mono('4', 9, 14),
        _mono('8', 10, 14),
      ]);

      expect(reconcileFixedPitchSpaces(band), isTrue);
      expect(band.getText(), 'TOTAL 57.48');
    });

    test('adds a space where monospace glyphs are a slot apart', () {
      final Band band = _band([
        _mono('I', 0, 12),
        _mono('T', 1, 14),
        _mono('E', 2, 14),
        _mono('M', 3, 16),
        _mono('1', 5, 10),
        _mono('.', 6, 4),
        _mono('5', 7, 14),
      ]);

      expect(reconcileFixedPitchSpaces(band), isTrue);
      expect(band.getText(), 'ITEM 1.5');
      final Artifact space = band.artifacts[4];
      expect(space.matchingCharacter, ' ');
      expect(
        space.rectFound.left,
        greaterThan(band.artifacts[3].rectFound.right),
      );
      expect(space.rectFound.right, lessThan(band.artifacts[5].rectFound.left));
    });

    test('drops a space between tabular digits in proportional text', () {
      // "CA 94105" where the narrow `1` leaves a word-sized blank after it:
      // 7 columns, less 3 of slot slack, is under the 6-column word gap.
      final Band band = _band([
        _glyph('C', 0, 15),
        _glyph('A', 17, 17),
        _space(36),
        _glyph('9', 42, 13),
        _glyph('4', 58, 14),
        _glyph('1', 75, 8),
        _space(85),
        _glyph('0', 90, 12),
        _glyph('5', 106, 13),
      ])..wordGapThreshold = 6;

      expect(reconcileFixedPitchSpaces(band), isTrue);
      expect(band.getText(), 'CA 94105');
    });

    test('drops a space after a narrow digit in small text', () {
      // "2025-06-15" at 12 px: the `1` leaves 4 columns, 1 of them slack.
      final Band band = _band([
        _glyph('-', 0, 4),
        _glyph('2', 6, 7),
        _glyph('1', 15, 5),
        _space(20),
        _glyph('5', 24, 7),
      ])..wordGapThreshold = 4;

      expect(reconcileFixedPitchSpaces(band), isTrue);
      expect(band.getText(), '-215');
    });

    test('keeps a word space after a narrow digit', () {
      final Band band = _band([
        _glyph('2', 0, 7),
        _glyph('1', 9, 5),
        _space(16),
        _glyph('5', 21, 7),
      ])..wordGapThreshold = 4;

      expect(reconcileFixedPitchSpaces(band), isFalse);
      expect(band.getText(), '21 5');
    });

    test('keeps a word space between two numbers', () {
      final Band band = _band([
        _glyph('1', 0, 12),
        _glyph('2', 15, 12),
        _space(29),
        _glyph('3', 38, 12),
        _glyph('4', 53, 12),
      ])..wordGapThreshold = 6;

      expect(reconcileFixedPitchSpaces(band), isFalse);
      expect(band.getText(), '12 34');
    });

    test('keeps digit spaces before space detection set a word gap', () {
      final Band band = _band([
        _glyph('9', 0, 13),
        _glyph('1', 16, 8),
        _space(26),
        _glyph('0', 31, 12),
      ]);

      expect(reconcileFixedPitchSpaces(band), isFalse);
      expect(band.getText(), '91 0');
    });

    test('needs two digits to know the width of a digit slot', () {
      final Band band = _band([
        _glyph('A', 0, 13),
        _glyph('1', 16, 8),
        _space(26),
        _glyph('B', 31, 12),
        _glyph('C', 46, 12),
      ])..wordGapThreshold = 6;

      expect(reconcileFixedPitchSpaces(band), isFalse);
      expect(band.getText(), 'A1 BC');
    });

    test('keeps spaces of proportional capitals', () {
      final Band band = _band([
        _glyph('B', 0, 16),
        _glyph('E', 20, 15),
        _space(37),
        _glyph('T', 45, 16),
        _glyph('H', 64, 17),
        _glyph('E', 85, 15),
        _space(102),
        _glyph('B', 110, 16),
        _glyph('E', 130, 15),
      ]);

      expect(reconcileFixedPitchSpaces(band), isFalse);
      expect(band.getText(), 'BE THE BE');
    });

    test('skips unrecognized artifacts and needs two glyphs', () {
      expect(reconcileFixedPitchSpaces(Band()), isFalse);
      final Band band = _band([
        _glyph('A', 0, 10),
        _glyph('', 12, 2),
        _space(16),
      ]);
      expect(reconcileFixedPitchSpaces(band), isFalse);
    });
  });

  group('Band.identifySpacesInBand', () {
    /// Glyphs [height] rows tall and 7 columns wide, separated by [gaps].
    Band inkedBand(int height, List<int> gaps) {
      final Band band = Band();
      int left = 0;
      for (int i = 0; i <= gaps.length; i++) {
        final Artifact glyph = Artifact(7, height);
        for (int y = 0; y < height; y++) {
          glyph.cellSet(3, y, true);
        }
        glyph.locationFound = IntOffset(left, 0);
        band.addArtifact(glyph);
        left += 7 + (i < gaps.length ? gaps[i] : 0);
      }
      return band;
    }

    test('reads a third of the glyph height as a word gap in small text', () {
      final Band band = inkedBand(12, [2, 2, 4, 2, 2]);
      band.identifySpacesInBand();

      expect(band.wordGapThreshold, 4);
      expect(band.spacesCount, 1);
      expect(band.artifacts[3].matchingCharacter, ' ');
    });

    test('keeps six columns as the word gap of larger text', () {
      final Band band = inkedBand(30, [2, 2, 4, 2, 2]);
      band.identifySpacesInBand();

      expect(band.wordGapThreshold, 6);
      expect(band.spacesCount, 0);
    });

    test('reads no word space where letter gaps only grow gradually', () {
      // Arial capitals at 40 px with letter spacing: straight sides (`H I`)
      // sit 11 columns apart, round and slanted ones 4 to 10.
      final Band band = inkedBand(30, [
        6, 7, 8, 9, 9, 7, 9, 11, 8, 10, 7, 8, 9, //
        9, 8, 7, 8, 6, 7, 7, 7, 4, 5, 5, 5,
      ]);
      band.identifySpacesInBand();

      expect(band.spacesCount, 0);
      expect(band.wordGapThreshold, 12);
    });

    test('moves the word gap up to where word gaps stand apart', () {
      // A third of the gaps times 1.6 is 5, inside the letter gaps; the
      // 8-column gaps stand apart from the widest letter gap, 5.
      final Band band = inkedBand(12, [2, 3, 2, 8, 4, 3, 5, 2, 8, 4, 3]);
      band.identifySpacesInBand();

      expect(band.wordGapThreshold, 7);
      expect(band.spacesCount, 2);
    });
  });

  group('Band.insertSpaceAt', () {
    test('fills a narrow blank without borders', () {
      final Band band = _band([_glyph('a', 0, 10), _glyph('b', 13, 10)]);
      band.insertSpaceAt(1);

      expect(band.getText(), 'a b');
      expect(band.artifacts[1].rectFound.left, 10);
      expect(band.artifacts[1].cols, 3);
    });

    test('keeps a border on each side of a wide blank', () {
      final Band band = _band([_glyph('a', 0, 10), _glyph('b', 20, 10)]);
      band.insertSpaceAt(1);

      expect(band.artifacts[1].rectFound.left, 12);
      expect(band.artifacts[1].cols, 6);
    });

    test('always leaves at least one column', () {
      final Band band = _band([_glyph('a', 0, 10), _glyph('b', 8, 10)]);
      band.insertSpaceAt(1);

      expect(band.artifacts[1].cols, 1);
    });
  });

  group('assets read narrow fixed-pitch glyphs without spaces', () {
    test('small text: spaces after colons, a narrow 1 kept whole', () async {
      final List<String> raw = await _rawBandTexts(
        'assets/test/small-text-dense.png',
      );
      expect(raw[0], 'Name: John Smith');
      // `1` and `]` tie at this size: beside a digit it reads `1`, and the
      // blank its slot leaves is no word space.
      expect(raw[1], endsWith('-15'), reason: raw[1]);
      expect(raw[2], startsWith('Reference: '), reason: raw[2]);
      expect(raw[3], startsWith('Amount: '), reason: raw[3]);
    });

    test('tabular digits in a postal code', () async {
      final List<String> raw = await _rawBandTexts(
        'assets/test/address-block.png',
      );
      expect(raw[1], endsWith(' 94105'), reason: raw[1]);
    });

    test('a monospace decimal point', () async {
      final List<String> raw = await _rawBandTexts(
        'assets/test/receipt-items.png',
      );
      expect(raw[4], endsWith(' 57.48'), reason: raw[4]);
      // Word and column spaces on the same monospace lines stay.
      expect(raw[1].split(' '), hasLength(4), reason: raw[1]);
    });

    test('monospace date separators', () async {
      final List<String> raw = await _rawBandTexts(
        'assets/test/lines-circles.png',
      );
      final String date = raw.firstWhere((line) => line.startsWith('2022'));
      expect(date, isNot(contains(' ')), reason: date);
    });
  });
}
