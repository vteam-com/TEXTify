// The example dashboard's default sample, rendered the way the dashboard
// renders it: colored text with letter spacing, in each of its fonts.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/core/generate_image.dart';
// ignore: avoid_relative_lib_imports
import '../example/lib/core/image_generator_input.dart';

/// The dashboard's font families and the files example/pubspec.yaml bundles
/// for them.
const Map<String, String> _dashboardFonts = <String, String>{
  'Arial': 'assets/test/arial.ttf',
  'Courier': 'example/assets/fonts/courier_new.ttf',
  'Helvetica': 'assets/test/helvetica.ttf',
  'Times New Roman': 'assets/test/times_new_roman.ttf',
};

Future<void> _loadDashboardFonts() async {
  for (final MapEntry<String, String> font in _dashboardFonts.entries) {
    final ByteData data = ByteData.sublistView(
      await File(font.value).readAsBytes(),
    );
    await (FontLoader(font.key)..addFont(Future.value(data))).load();
  }
}

/// Reads the dashboard's default lines rendered in [fontFamily]; returns the
/// raw band texts and the final text lines.
Future<({List<String> raw, List<String> text})> _readSample(
  Textify textify,
  String fontFamily,
) async {
  final ImageGeneratorInput settings = ImageGeneratorInput.empty();
  final ui.Image image = await createColorImageUsingTextPainter(
    backgroundColor: settings.imageBackgroundColor,
    lines: ImageGeneratorInput.defaultTextLines,
    textColor: settings.imageForegroundColor,
    fontFamily: fontFamily,
    fontSize: settings.fontSize.toInt(),
  );
  final String text = await textify.getTextFromImage(image: image);
  return (
    raw: textify.bands.list.map((band) => band.getText()).toList(),
    text: text.split('\n'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Textify textify;
  setUpAll(() async {
    await _loadDashboardFonts();
    textify = await Textify(
      config: const TextifyConfig(applyDictionaryCorrection: false),
    ).init(pathToAssetsDefinition: 'assets/matrices.json');
  });

  test('Courier New sample reads every line, spacing and case', () async {
    // Monospace slots frame narrow glyphs with word-wide blanks, and the
    // average of all template fonts ranks Courier's slab I and l too low.
    final sample = await _readSample(textify, 'Courier');

    expect(sample.raw, ImageGeneratorInput.defaultTextLines);
    expect(sample.text, ImageGeneratorInput.defaultTextLines);
  });

  test('Arial and Times New Roman samples read every line exactly', () async {
    // Proportional letter gaps grow gradually up to straight-sided pairs
    // (`H I`): no word space stands apart from them.
    for (final String fontFamily in <String>['Arial', 'Times New Roman']) {
      final sample = await _readSample(textify, fontFamily);

      expect(
        sample.text,
        ImageGeneratorInput.defaultTextLines,
        reason: fontFamily,
      );
    }
  });

  test('every dashboard font reads both letter lines exactly', () async {
    for (final String fontFamily in _dashboardFonts.keys) {
      final sample = await _readSample(textify, fontFamily);

      expect(
        sample.text.take(2),
        ImageGeneratorInput.defaultTextLines.take(2),
        reason: fontFamily,
      );
    }
  });
}
