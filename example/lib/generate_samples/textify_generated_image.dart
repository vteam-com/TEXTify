import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/background_ocr.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// Widget for textifying generated images.
///
/// Provides functionality to process and display generated images with text.
class TextifyingImage extends StatefulWidget {
  const TextifyingImage({
    super.key,
    required this.config,
    required this.image,
    required this.expectedText,
  });

  /// The OCR configuration used to process [image].
  final TextifyConfig config;
  final String expectedText;
  final ui.Image image;
  @override
  State<TextifyingImage> createState() => _TextifyingImageState();
}

class _TextifyingImageState extends State<TextifyingImage> {
  String _extractedText = '';
  bool _isProcessing = false;
  String _lastError = '';
  @override
  void initState() {
    super.initState();
    _processImage();
  }

  @override
  void didUpdateWidget(TextifyingImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image ||
        oldWidget.expectedText != widget.expectedText) {
      _processImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isProcessing) {
      return const Center(
        child: CupertinoActivityIndicator(radius: kActivityIndicatorRadius),
      );
    }

    if (_lastError.isEmpty) {
      return Text(_extractedText);
    }
    return Text(_lastError);
  }

  /// Processes a generated image to extract text information.
  ///
  /// This method takes a generated image, performs OCR processing on it,
  /// and extracts character information. It handles the complete pipeline of
  /// image processing including background removal, artifact detection, and
  /// text recognition.
  ///
  /// The method returns a result containing the extracted characters and their
  /// positions within the image.
  Future<void> _processImage() async {
    if (_isProcessing) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      final result = await processImageWithBackgroundIsolate(
        image: widget.image,
        config: widget.config,
        characterDefinitionsJson: Textify.characterDefinitions.toJsonString(),
      );
      setState(() {
        _extractedText = result.textFound;
        _isProcessing = false;
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _lastError = e.toString();
      });
    }
  }
}
