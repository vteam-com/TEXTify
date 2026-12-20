// ignore_for_file: unnecessary_this

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

const double _imageGeneratorInputFontSize = 40;

/// Input widget for image generation.
///
/// Allows users to input parameters for generating images with text.
class ImageGeneratorInput {
  ImageGeneratorInput({
    required this.textLines,
    required this.fontSize,
    required this.imageBackgroundColor,
    required this.imageForegroundColor,
    required this.selectedFont,
    this.lastUpdated,
  });

  factory ImageGeneratorInput.empty() {
    return ImageGeneratorInput(
      textLines: List.of(defaultTextLines),
      fontSize: _imageGeneratorInputFontSize,
      imageBackgroundColor: Colors.yellow.shade100,
      imageForegroundColor: Colors.pink,
      selectedFont: 'Arial',
      lastUpdated: DateTime.now(),
    );
  }

  /// The default text of each line, top to bottom.
  static const List<String> defaultTextLines = [
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
    'abcdefghijklmnopqrstuvwxyz',
    '0123456789/\\(){}[]<>,;:.!@#\$&*-+=?',
  ];

  /// The text of each line, top to bottom.
  List<String> textLines;
  double fontSize;
  Color imageBackgroundColor;
  Color imageForegroundColor;
  String selectedFont;

  DateTime? lastUpdated;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other.runtimeType != runtimeType) {
      return false;
    }

    return other is ImageGeneratorInput &&
        listEquals(textLines, other.textLines) &&
        fontSize == other.fontSize &&
        imageForegroundColor == other.imageForegroundColor &&
        imageBackgroundColor == other.imageBackgroundColor &&
        selectedFont == other.selectedFont &&
        lastUpdated == other.lastUpdated;
  }

  @override
  int get hashCode {
    return Object.hashAll(textLines) ^
        fontSize.hashCode ^
        imageBackgroundColor.hashCode ^
        imageForegroundColor.hashCode ^
        selectedFont.hashCode ^
        lastUpdated.hashCode;
  }

  /// Creates a clone of this widget.
  ///
  /// This method creates a new instance of ImageGeneratorInput with the same
  /// properties as the current instance.
  ///
  /// @return A new ImageGeneratorInput widget with cloned properties
  ImageGeneratorInput clone() {
    return ImageGeneratorInput(
      textLines: List.of(this.textLines),
      fontSize: this.fontSize,
      imageBackgroundColor: this.imageBackgroundColor,
      imageForegroundColor: this.imageForegroundColor,
      selectedFont: this.selectedFont,
      lastUpdated: this.lastUpdated,
    );
  }
}

/// The current settings used to generate the source image.
ImageGeneratorInput imageSettings = ImageGeneratorInput.empty();

/// The settings last used to generate the image source, used to detect changes.
ImageGeneratorInput lastImageSettingsUseForImageSource =
    ImageGeneratorInput.empty();
