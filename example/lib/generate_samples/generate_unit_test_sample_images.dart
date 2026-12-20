import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/generate_image.dart';
import 'package:textify_dashboard/generate_samples/textify_generated_image.dart';
import 'package:textify_dashboard/widgets/gap.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const int _initialNumberOfImageToGenerate = 10;
const double _borderRadiusCircularRadius = 16;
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

/// Screen for generating unit test sample images.
///
/// Allows users to generate and manage sample images used for testing the OCR functionality.
class GenerateImagesForUnitTestsScreen extends StatefulWidget {
  const GenerateImagesForUnitTestsScreen({super.key, required this.config});

  /// The OCR configuration used to process each generated image.
  final TextifyConfig config;

  @override
  State<GenerateImagesForUnitTestsScreen> createState() => _ContentState();
}

class _ContentState extends State<GenerateImagesForUnitTestsScreen> {
  bool _cancel = false;
  final bool _completed = false;
  List<Widget> imagesWithTextGenerated = [];
  int numberOfImageToGenerate = _initialNumberOfImageToGenerate;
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
                itemBuilder: (_, index) {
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
      padding: EdgeInsets.all(kPadding),
      margin: EdgeInsets.all(kPadding),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(kTranslucentAlpha),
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
            padding: EdgeInsets.all(kPadding),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 1),
            ),
            child: TextifyingImage(
              config: widget.config,
              image: image,
              expectedText: expectedText,
            ),
          ),
        ],
      ),
    );
  }

  /// Generates sample images for unit testing.
  ///
  /// This method creates and saves sample images based on character definitions
  /// and templates. It processes each character definition to generate multiple
  /// variations of the characters with different styling options, including
  /// various font sizes, line weights, and other visual properties.
  ///
  /// The generated images are saved in a specific directory structure for use
  /// in unit tests and quality assurance.
  Future<void> _generateImages() async {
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
