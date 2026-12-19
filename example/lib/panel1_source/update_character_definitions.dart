import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/artifact_serialize.dart';
import 'package:textify/character_definition.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/background_ocr.dart';
import 'package:textify_dashboard/generate_samples/generate_image.dart';
import 'package:textify_dashboard/panel1_source/image_source_generated.dart';
import 'package:textify_dashboard/panel1_source/processed_character.dart';
import 'package:textify_dashboard/widgets/gap.dart';
part 'update_character_definitions.character_generation_body.dart';

/// Screen for character generation.
///
/// Allows users to generate and update character definitions for OCR processing.
class CharacterGenerationScreen extends StatelessWidget {
  const CharacterGenerationScreen({
    super.key,
    required this.onComplete,
    required this.availableFonts,
  });
  final List<String> availableFonts;
  final Function onComplete;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Character Generation')),
      body: CharacterGenerationBody(
        availableFonts: availableFonts,
        onComplete: onComplete,
      ),
    );
  }
}
