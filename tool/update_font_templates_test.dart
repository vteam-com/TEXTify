/// Tool to regenerate character templates, or the flags measured with them,
/// from the embedded fonts rendered at 40 px bold. Run with:
///
///   flutter test tool/update_font_templates_test.dart
///
/// This overwrites assets/matrices.json, keeping its indented layout so a
/// change shows up as a readable diff. Check every run with tool/check.sh:
/// the stored templates were built in stages and a wholesale refresh scores
/// lower than they do.
///
/// Choose what to run with `--dart-define` options:
///
/// - `TEMPLATE_SET=letters|digits|symbols|all` (default `letters`): the
///   characters, where `symbols` covers punctuation and other
///   non-alphanumeric characters.
/// - `TEMPLATE_CHARS=...`: exactly these characters instead of a set, for
///   example `TEMPLATE_CHARS=.,`.
/// - `TEMPLATE_FONTS=Courier,Arial`: only these fonts (default: all).
/// - `TEMPLATE_MODE=images|flags` (default `images`): `images` replaces the
///   template matrices; `flags` keeps them and only records, per character,
///   whether it reaches below the baseline of the "A" and "W" around it, in
///   at least half of the fonts.
///
///   flutter test tool/update_font_templates_test.dart \
///     --dart-define=TEMPLATE_CHARS=. --dart-define=TEMPLATE_FONTS=Courier
///
/// Every character is rendered as "A x W", so marks such as `-`, `.` or `'`
/// keep their height relative to the cap height and baseline of the line,
/// the same frame the OCR input gives them. 40 px keeps the normalized
/// 40x60 templates smooth: at 24 px each source pixel becomes a block of
/// six rows. Characters the renderer splits into more than one artifact
/// here (such as `"`) keep their stored template and flags.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/band_baseline.dart';
import 'package:textify/character_definitions.dart';
import 'package:textify/image_helpers.dart';
import 'package:textify/textify.dart';

// Which characters to process: letters, digits, symbols or all.
const String _templateSet = String.fromEnvironment(
  'TEMPLATE_SET',
  defaultValue: 'letters',
);

// Exact characters to process; overrides TEMPLATE_SET when set.
const String _templateChars = String.fromEnvironment('TEMPLATE_CHARS');

// Comma-separated font families to process; empty means all.
const String _templateFonts = String.fromEnvironment('TEMPLATE_FONTS');

// images: replace template matrices; flags: only record measured flags.
const String _templateMode = String.fromEnvironment(
  'TEMPLATE_MODE',
  defaultValue: 'images',
);

// Large enough that normalizing to 40x60 does not turn pixels into blocks.
const int _templateFontSize = 40;

// Render canvas: wide enough for "A X W" with padding.
const int _templateImageWidth = _templateFontSize * 6;
const int _templateImageHeight = _templateFontSize * 3;

const List<({String family, String assetPath})> _fonts = [
  (family: 'Arial', assetPath: 'assets/test/arial.ttf'),
  (family: 'Helvetica', assetPath: 'assets/test/helvetica.ttf'),
  (family: 'Times New Roman', assetPath: 'assets/test/times_new_roman.ttf'),
  (family: 'Courier', assetPath: 'assets/fonts/CourierPrime-Regular.ttf'),
];

Future<void> _loadFont(String family, String assetPath) async {
  final ByteData fontData = await rootBundle.load(assetPath);
  final FontLoader loader = FontLoader(family)..addFont(Future.value(fontData));
  await loader.load();
}

Future<ui.Image> _renderTemplateImage(String text, String fontFamily) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);

  final ui.Paint bg = ui.Paint()..color = Colors.white;
  canvas.drawRect(
    ui.Rect.fromLTWH(
      0,
      0,
      _templateImageWidth.toDouble(),
      _templateImageHeight.toDouble(),
    ),
    bg,
  );

  final TextPainter textPainter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: Colors.black,
        fontSize: _templateFontSize.toDouble(),
        fontWeight: FontWeight.bold,
        fontFamily: fontFamily,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  textPainter.paint(canvas, const Offset(4, 4));

  final ui.Picture picture = recorder.endRecording();
  return picture.toImage(_templateImageWidth, _templateImageHeight);
}

/// Renders "A [char] W" and returns the middle artifact, or null when the
/// render does not split into exactly those three artifacts.
Future<Artifact?> _renderCharacter(
  Textify textify,
  String fontFamily,
  String char,
) async {
  final ui.Image image = await _renderTemplateImage('A $char W', fontFamily);
  final ui.Image imageOptimized = await imageToBlackOnWhite(image);
  final Artifact imageAsMatrix = await Artifact.artifactFromImage(
    imageOptimized,
  );

  textify.extractBandsAndArtifacts(imageAsMatrix);

  if (textify.bands.list.isEmpty) {
    return null;
  }

  final List<Artifact> artifacts = textify.bands.list.first.artifacts
      .where((Artifact artifact) => artifact.isNotEmpty)
      .toList();

  // Expect exactly 3 isolated artifacts: A, the target char, W.
  return artifacts.length == 3 ? artifacts[1] : null;
}

/// Normalizes [target] and upserts it as [char]'s template for [fontFamily].
void _upsertTemplate(Artifact target, String fontFamily, String char) {
  final Artifact matrix = target.createNormalizeMatrix(
    CharacterDefinition.templateWidth,
    CharacterDefinition.templateHeight,
  );
  if (matrix.isNotEmpty) {
    Textify.characterDefinitions.upsertTemplate(fontFamily, char, matrix);
  }
}

List<String> _charactersToProcess() {
  if (_templateChars.isNotEmpty) {
    return _templateChars.split('');
  }
  final List<String> letters = [...letterUpperCase, ...letterLowerCase];
  final List<String> symbols = [
    ...punctuationMarks.where((String char) => char != ' '),
    ...otherCharacters,
  ];
  return switch (_templateSet) {
    'letters' => letters,
    'digits' => digits,
    'symbols' => symbols,
    'all' => [...letters, ...digits, ...symbols],
    _ => throw ArgumentError.value(
      _templateSet,
      'TEMPLATE_SET',
      'expected letters, digits, symbols or all',
    ),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Update templates ($_templateMode) at ${_templateFontSize}px', () async {
    if (_templateMode != 'images' && _templateMode != 'flags') {
      throw ArgumentError.value(
        _templateMode,
        'TEMPLATE_MODE',
        'expected images or flags',
      );
    }
    final Set<String> fontFilter = _templateFonts.isEmpty
        ? <String>{}
        : _templateFonts.split(',').map((f) => f.trim()).toSet();
    final fonts = _fonts.where(
      (font) => fontFilter.isEmpty || fontFilter.contains(font.family),
    );

    // Load every font before initialising Textify.
    for (final font in fonts) {
      await _loadFont(font.family, font.assetPath);
    }

    final Textify textify = await Textify().init(
      pathToAssetsDefinition: 'assets/matrices.json',
    );

    for (final String char in _charactersToProcess()) {
      int rendered = 0;
      int descending = 0;
      for (final font in fonts) {
        final Artifact? target = await _renderCharacter(
          textify,
          font.family,
          char,
        );
        if (target == null) {
          continue;
        }
        rendered++;
        if (descendsBelowBaseline(target)) {
          descending++;
        }
        if (_templateMode == 'images') {
          _upsertTemplate(target, font.family, char);
        }
      }
      if (_templateMode == 'flags' && rendered > 0) {
        Textify.characterDefinitions.setDescendsBelowBaseline(
          char,
          descending * 2 >= rendered,
        );
      }
    }

    final Object? json = jsonDecode(
      Textify.characterDefinitions.toJsonString(),
    );
    final File outFile = File('assets/matrices.json');
    await outFile.writeAsString(
      const JsonEncoder.withIndent('    ').convert(json),
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
