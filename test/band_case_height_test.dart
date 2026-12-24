import 'package:flutter_test/flutter_test.dart';
import 'package:textify/band.dart';
import 'package:textify/band_case_height.dart';

/// Builds a glyph [height] rows tall at the bottom of a [rows]-tall cell.
Artifact _glyph(String character, int height, {int rows = 20}) {
  final Artifact artifact = Artifact(3, rows);
  for (int y = rows - height; y < rows; y++) {
    for (int x = 0; x < 3; x++) {
      artifact.cellSet(x, y, true);
    }
  }
  artifact.matchingCharacter = character;
  return artifact;
}

Band _band(List<Artifact> artifacts) {
  final Band band = Band();
  artifacts.forEach(band.addArtifact);
  return band;
}

String _text(Band band) =>
    band.artifacts.map((artifact) => artifact.matchingCharacter).join();

void main() {
  group('refineCaseTwinsByHeight', () {
    test('uses x-height and cap height to re-case shape twins', () {
      final Band band = _band([
        _glyph('T', 20),
        _glyph('S', 10), // as short as the lowercase letters
        _glyph('n', 10),
        _glyph('o', 20), // as tall as the capitals
        _glyph('b', 20),
        _glyph('1', 20),
      ]);
      refineCaseTwinsByHeight(band);
      expect(_text(band), 'TsnOb1');
    });

    test('keeps a twin when the other case is not supported', () {
      final Band band = _band([
        _glyph('T', 20),
        _glyph('S', 10),
        _glyph('n', 10),
        _glyph('o', 20),
        _glyph('b', 20),
      ]);
      // Lowercase letters only: `S` may become `s`, `o` may not become `O`.
      refineCaseTwinsByHeight(
        band,
        supportedCharacters: 'abcdefghijklmnopqrstuvwxyzT',
      );
      expect(_text(band), 'Tsnob');
    });

    test('leaves the band unchanged without both references', () {
      final Band upperOnly = _band([_glyph('A', 20), _glyph('s', 10)]);
      refineCaseTwinsByHeight(upperOnly);
      expect(_text(upperOnly), 'As');

      final Band lowerOnly = _band([_glyph('n', 10), _glyph('S', 10)]);
      refineCaseTwinsByHeight(lowerOnly);
      expect(_text(lowerOnly), 'nS');
    });

    test('ignores an x-height too close to the cap height', () {
      final Band band = _band([
        _glyph('A', 20),
        _glyph('n', 19),
        _glyph('s', 20),
      ]);
      refineCaseTwinsByHeight(band);
      expect(_text(band), 'Ans');
    });

    test('takes the median of an even number of references', () {
      final Band band = _band([
        _glyph('A', 20),
        _glyph('E', 18),
        _glyph('n', 10),
        _glyph('S', 11),
        _glyph(' ', 0),
      ]);
      refineCaseTwinsByHeight(band);
      expect(_text(band), 'AEns ');
    });
  });
}
