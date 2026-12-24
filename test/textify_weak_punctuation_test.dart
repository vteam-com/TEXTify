import 'package:flutter_test/flutter_test.dart';
import 'package:textify/band.dart';
import 'package:textify/models/int_offset.dart';
import 'package:textify/textify.dart';

/// A copy of [character]'s first template, unmatched, placed at column [x].
Artifact _glyph(String character, int x) {
  final Artifact artifact = Artifact.fromMatrix(
    Textify.characterDefinitions.getDefinition(character)!.matrices.first,
  )..matchingCharacter = '';
  artifact.setBothLocation(IntOffset(x, 0));
  return artifact;
}

/// A flat mark too sparse to match any template well: a dotted bar.
Artifact _faintBar(int x) {
  final Artifact artifact = Artifact(40, 60);
  for (int y = 28; y < 32; y += 2) {
    for (int column = 0; column < 40; column += 5) {
      artifact.cellSet(column, y, true);
    }
  }
  artifact.setBothLocation(IntOffset(x, 0));
  return artifact;
}

Band _band(List<Artifact> artifacts) {
  final Band band = Band();
  artifacts.forEach(band.addArtifact);
  return band;
}

String _raw(Band band) =>
    band.artifacts.map((artifact) => artifact.matchingCharacter).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Textify textify;
  setUpAll(() async {
    textify = await Textify().init(
      pathToAssetsDefinition: 'assets/matrices.json',
    );
  });

  test('a faint bar scores too weakly to be matched on its own', () {
    final double best = textify
        .getMatchingScoresOfNormalizedMatrix(_faintBar(0))
        .first
        .score;
    expect(best, lessThan(textify.config.matchingThreshold));
  });

  test('a faint flat mark between digits is recovered as a dash', () async {
    final Band band = _band([_glyph('1', 0), _faintBar(50), _glyph('2', 100)]);
    expect(await textify.getTextInBands(listOfBands: [band]), '1-2');
  });

  test('a faint flat mark between letters is not forced to a dash', () async {
    final Band band = _band([_glyph('A', 0), _faintBar(50), _glyph('B', 100)]);
    await textify.getTextInBands(listOfBands: [band]);
    expect(band.artifacts[1].matchingCharacter, isNot('-'));
  });

  test(
    'a faint mark in a punctuation line takes its best punctuation',
    () async {
      int x = 0;
      final Band band = _band([
        _glyph('.', x),
        _glyph(',', x += 50),
        _faintBar(x += 50),
        _glyph(';', x += 50),
        _glyph('.', x += 50),
      ]);
      await textify.getTextInBands(listOfBands: [band]);
      expect(_raw(band), '.,-;.');
    },
  );
}
