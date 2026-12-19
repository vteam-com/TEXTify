import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/character_definition.dart';
import 'package:textify/image_helpers.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/generate_samples/generate_image.dart';
import 'package:textify_dashboard/generate_samples/processed_character.dart';
import 'package:textify_dashboard/generate_samples/textify_generated_image.dart';
import 'package:textify_dashboard/panel1_source/image_source_generated.dart';
import 'package:textify_dashboard/widgets/gap.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';

const int _initialNumberOfImageToGenerate = 10;
const double _edgeInsetsAllValue = 8;
const double _borderRadiusCircularRadius = 16;
const int _withAlphaA = 100;
const double _boxShadowBlurRadius = 15;
const double _boxShadowSpreadRadius = 5;
const double _offsetDx = 5;
const double _offsetDy = 5;
const double _sizedBoxWidth = 500;
const double _containerImageAndTextEdgeInsetsAllValue = 8.0;
const double _columnSpacing = 20;
const double _containerWidth = 200;
const double _contentStateEdgeInsetsAllValue = 40.0;
const double _contentStateColumnSpacing = 10;
const int _updateSingleCharSingleFontValue = 40;
const int _updateSingleCharSingleFontValue2 = 6;
const int _generateImageDrawTextImageHeight = 60;
const int _lengthLimit = 3;

/// Screen for generating unit test sample images.
///
/// Allows users to generate and manage sample images used for testing the OCR functionality.
class GenerateImagesForUnitTestsScreen extends StatefulWidget {
  const GenerateImagesForUnitTestsScreen({super.key, required this.textify});
  final Textify textify;

  @override
  State<GenerateImagesForUnitTestsScreen> createState() => _ContentState();
}

class _ContentState extends State<GenerateImagesForUnitTestsScreen> {
  bool _cancel = false;
  final bool _completed = false;
  String displayDetailsForCharacter = '';
  String displayDetailsForCharacterProblems = '';
  List<Widget> imagesWithTextGenerated = [];
  int numberOfImageToGenerate = _initialNumberOfImageToGenerate;
  Map<String, ProcessedCharacter> processedCharacters = {};
  late final Textify textify;
  @override
  void initState() {
    super.initState();

    _generateImages();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Generate Test Images')),
      body: Padding(
        padding: const EdgeInsets.all(_contentStateEdgeInsetsAllValue),
        child: Column(
          spacing: _contentStateColumnSpacing,
          children: [
            Padding(
              padding: const EdgeInsets.all(
                _containerImageAndTextEdgeInsetsAllValue,
              ),
              child: Text(_completed ? 'Completed' : 'Processing'),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: imagesWithTextGenerated.length,
                itemBuilder: (context, index) {
                  return imagesWithTextGenerated[index];
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton(
                  child: Text(_completed ? 'Close' : 'Cancel'),
                  onPressed: () {
                    if (_completed) {
                      Navigator.pop(context);
                    } else {
                      setState(() {
                        _cancel = true;
                      });
                    }
                  },
                ),
                gap(),
                if (_completed)
                  OutlinedButton(
                    child: Text('Copy as "matrices.json"'),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: Textify.characterDefinitions.toJsonString(),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Builds a widget that displays an image with associated text.
///
/// This widget combines an image and its corresponding text in a vertical layout
/// with appropriate spacing and styling.
///
/// Parameters:
///   - [title]: The title to display above the image and text.
///   - [image]: The image to display.
///   - [expectedText]: The text associated with the image.
///
/// Returns:
///   A [Widget] that displays the image and text.
Widget containerImageAndText(
    String title,
    ui.Image image,
    String expectedText,
  ) {
    return Container(
      padding: EdgeInsets.all(_edgeInsetsAllValue),
      margin: EdgeInsets.all(_edgeInsetsAllValue),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(_withAlphaA),
            blurRadius: _boxShadowBlurRadius,
            spreadRadius: _boxShadowSpreadRadius,
            offset: Offset(_offsetDx, _offsetDy),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _sizedBoxWidth,
            child: ImageViewer(image: image),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(
                _containerImageAndTextEdgeInsetsAllValue,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: _columnSpacing,
                children: [Text(title), Text(expectedText)],
              ),
            ),
          ),
          Container(
            width: _containerWidth,
            padding: EdgeInsets.all(_edgeInsetsAllValue),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 1),
            ),
            child: TextifyingImage(
              textify: widget.textify,
              image: image,
              expectedText: expectedText,
            ),
          ),
        ],
      ),
    );
  }

  /// Updates the character definition for a single character and a single font.
  ///
  /// This function generates an image for the given character and font, processes
  /// the image to find artifacts, and updates the character definition accordingly.
  ///
  /// Args:
  ///   char: The character to be processed.
  ///   fontName: The name of the font to be used.
  ///   processedCharacter: An object to store the processed character information.
  ///
  /// Returns:
  ///   A list of dynamic problems encountered during the processing.
  Future<void> updateSingleCharSingleFont(
    String char,
    String fontName,
    ProcessedCharacter processedCharacter,
  ) async {
    // Generate an image for the character and font
    final ui.Image newImageSource = await generateImageDrawText(
      imageWidth:
          _updateSingleCharSingleFontValue * _updateSingleCharSingleFontValue2,
      imageHeight: _generateImageDrawTextImageHeight,
      // Surround the character with 'A' and 'W' for better detection
      text: 'A $char W',
      fontFamily: fontName,
      fontSize: imageSettings.fontSize.toInt(),
    );

    // Apply image processing pipeline
    final ui.Image imageOptimized = await imageToBlackOnWhite(newImageSource);
    final Artifact imageAsMatrix = await Artifact.artifactFromImage(
      imageOptimized,
    );

    // Find artifacts from the binary image
    textify.extractBandsAndArtifacts(imageAsMatrix);

    // If there is only one band (expected for a single character)
    if (textify.bands.length == 1) {
      final List<Artifact> artifactsInTheFirstBand =
          textify.bands.list.first.artifacts;

      // Filter out artifacts with empty matrices (spaces)
      final artifactsInTheFirstBandNoSpaces = artifactsInTheFirstBand
          .where((Artifact artifact) => artifact.isNotEmpty)
          .toList();

      // If there are exactly three artifacts (expected for a single character)
      if (artifactsInTheFirstBandNoSpaces.length == _lengthLimit) {
        final targetArtifact = artifactsInTheFirstBandNoSpaces[1]; // The middle artifact is the target

        // Create a normalized matrix for the character definition
        final Artifact matrix = targetArtifact.createNormalizeMatrix(
          CharacterDefinition.templateWidth,
          CharacterDefinition.templateHeight,
        );

        // Update the character definition with the new matrix
        final wasNewDefinition = Textify.characterDefinitions.upsertTemplate(
          fontName,
          char,
          matrix,
        );

        // If the matrix is empty, add a problem message
        if (matrix.isEmpty) {
          processedCharacter.problems.add('***** NO Content found');
        } else {
          // Add a description with the font name, whether it's a new definition, and the matrix
          processedCharacter.description.add(
            '$fontName  IsNew:$wasNewDefinition    $matrix',
          );
        }

        // Add the target artifact to the processed character
        processedCharacter.artifacts.add(targetArtifact);
      } else {
        // If the number of artifacts is not 3, add a problem message
        processedCharacter.problems.add('Not found');

        // Merge all artifacts into the first one
        if (artifactsInTheFirstBandNoSpaces.isNotEmpty) {
          final firstArtifact = artifactsInTheFirstBandNoSpaces[0];
          for (int i = 1; i < artifactsInTheFirstBandNoSpaces.length; i++) {
            firstArtifact.mergeArtifact(artifactsInTheFirstBandNoSpaces[i]);
          }
          processedCharacter.artifacts.add(
            firstArtifact,
          ); // Add the merged artifact
        } else {
          processedCharacter.problems.add(
            'No artifacts found',
          ); // Add a problem message if no artifacts were found
        }
      }
    }
  }

  Future<void> _generateImages() async {
    this.textify = await Textify(
      config: const TextifyConfig(excludeLongLines: false),
    ).init();

    for (int i = 0; i < numberOfImageToGenerate; i++) {
      final text = '$i The Quick Brown Fox\n123.45';
      final int fontSize = 10 + (i * 2);
      final String font = 'Arial';
      final int imageWidth = 400;
      final int imageHeight = 200;

      final image = await generateImageDrawText(
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        text: text,
        fontFamily: font,
        fontSize: fontSize,
      );

      if (_cancel) {
        break;
      }
      imagesWithTextGenerated.add(
        containerImageAndText(
          '($i) $imageWidth X $imageHeight  "$font", $fontSize',
          image,
          text,
        ),
      );
    }

    setState(() {
      // update
    });
  }
}
