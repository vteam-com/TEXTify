import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_morphology.dart' as morphology;
import 'package:textify/artifact_region.dart';
import 'package:textify/image_helpers.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';

/// Result of processing an image through OCR steps.
///
/// Contains the processed image data, regions found, and histograms for each region.
class StepProcessingResult {
  const StepProcessingResult({
    required this.binaryImage,
    required this.dilatedImage,
    required this.regions,
    required this.regionHistograms,
  });

  final Artifact binaryImage;
  final Artifact dilatedImage;
  final List<IntRect> regions;
  final List<List<int>> regionHistograms;
}

/// Processes an image using background isolate for OCR processing.
///
/// This function takes a UI image and processes it in a separate isolate to
/// avoid blocking the main UI thread. It uses the provided textify configuration
/// and character definitions to perform OCR recognition.
///
/// @param image The UI image to process
/// @param config The TextifyConfig instance with configuration settings
/// @param characterDefinitionsJson JSON string containing character definitions
/// @return A future that completes with the processed Textify result
Future<Textify> processImageWithBackgroundIsolate({
  required ui.Image image,
  required TextifyConfig config,
  required String characterDefinitionsJson,
}) async {
  final ByteData? data = await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  if (data == null) {
    throw StateError('Unable to read RGBA bytes from the source image.');
  }

  final Uint8List rgbaBytes = data.buffer.asUint8List();
  final _BackgroundOcrRequest request = _BackgroundOcrRequest(
    rgbaBytes: TransferableTypedData.fromList([rgbaBytes]),
    width: image.width,
    height: image.height,
    config: config,
    characterDefinitionsJson: characterDefinitionsJson,
    supportedCharacters: '',
  );

  return compute<_BackgroundOcrRequest, Textify>(
    _runOcrOnIsolate,
    request,
    debugLabel: 'textify-ocr-worker',
  );
}

/// Processes an image for step-by-step processing using background isolate.
///
/// This function takes a UI image and processes it in a separate isolate to
/// perform preprocessing steps. It returns the results including binary and dilated images,
/// regions found, and histograms for each region.
///
/// @param image The UI image to process
/// @param kernelSize The size of the kernel used for dilation operations
/// @return A future that completes with the StepProcessingResult containing processing data
Future<StepProcessingResult> processImageForStepsWithBackgroundIsolate({
  required ui.Image image,
  required int kernelSize,
}) async {
  final ByteData? data = await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  if (data == null) {
    throw StateError('Unable to read RGBA bytes from the source image.');
  }

  final Uint8List rgbaBytes = data.buffer.asUint8List();
  final _BackgroundStepRequest request = _BackgroundStepRequest(
    rgbaBytes: TransferableTypedData.fromList([rgbaBytes]),
    width: image.width,
    height: image.height,
    kernelSize: kernelSize,
  );

  return compute<_BackgroundStepRequest, StepProcessingResult>(
    _runStepPipelineOnIsolate,
    request,
    debugLabel: 'textify-steps-worker',
  );
}

/// Isolate entry point that runs the full OCR pipeline.
///
/// Rebuilds the binary image from the transferred RGBA bytes, loads the
/// character definitions sent from the main isolate, and returns a [Textify]
/// instance holding the recognized text, bands and artifacts.
Future<Textify> _runOcrOnIsolate(_BackgroundOcrRequest request) async {
  final Uint8List rgbaBytes = request.rgbaBytes.materialize().asUint8List();
  final Artifact imageAsMatrix = _artifactFromRgbaBytes(
    rgbaBytes,
    request.width,
    request.height,
  );

  Textify.characterDefinitions.fromJsonString(request.characterDefinitionsJson);
  final Textify textify = Textify(config: request.config);
  await textify.getTextFromMatrix(
    imageAsMatrix: imageAsMatrix,
    supportedCharacters: request.supportedCharacters,
  );
  return textify;
}

/// Isolate entry point that computes the intermediate steps shown in the UI.
///
/// Produces the binary image, its dilation (kernel size clamped to the image
/// bounds), the sub-regions found in the dilated image, and a column
/// histogram for each region.
StepProcessingResult _runStepPipelineOnIsolate(_BackgroundStepRequest request) {
  final Uint8List rgbaBytes = request.rgbaBytes.materialize().asUint8List();
  final Artifact binaryImage = _artifactFromRgbaBytes(
    rgbaBytes,
    request.width,
    request.height,
  );
  final int maxKernelSize = max(1, min(binaryImage.cols, binaryImage.rows));
  final int boundedKernelSize = request.kernelSize.clamp(1, maxKernelSize);
  final Artifact dilatedImage = morphology.dilateArtifact(
    matrixImage: binaryImage,
    kernelSize: boundedKernelSize,
  );
  final List<IntRect> regions = dilatedImage.findSubRegions();
  final List<List<int>> regionHistograms = _getHistograms(binaryImage, regions);

  return StepProcessingResult(
    binaryImage: binaryImage,
    dilatedImage: dilatedImage,
    regions: regions,
    regionHistograms: regionHistograms,
  );
}

/// Converts raw RGBA bytes into a black-on-white binary [Artifact].
///
/// Uses the library's [rgbaToBlackOnWhite], the same conversion as
/// `imageToBlackOnWhite`, so isolate results match the main-isolate path.
/// Returns an empty artifact for non-positive dimensions and throws an
/// [ArgumentError] if [rgbaBytes] is too short.
Artifact _artifactFromRgbaBytes(Uint8List rgbaBytes, int width, int height) {
  if (width <= 0 || height <= 0) {
    return Artifact(0, 0);
  }
  return Artifact.fromUint8List(
    rgbaToBlackOnWhite(rgbaBytes, width, height),
    width,
  );
}

List<List<int>> _getHistograms(Artifact binaryImage, List<IntRect> regions) {
  final List<List<int>> regionHistograms = [];
  for (final IntRect region in regions) {
    regionHistograms.add(_getHistogramForRegion(binaryImage, region));
  }
  return regionHistograms;
}

/// Returns the count of foreground pixels in each column of [region].
///
/// The returned list has one entry per column, from `region.left` to
/// `region.right` (exclusive).
List<int> _getHistogramForRegion(Artifact binaryImage, IntRect region) {
  final List<int> histogram = List<int>.filled(region.width, 0);
  int column = 0;
  for (int x = region.left; x < region.right; x++) {
    for (int y = region.top; y < region.bottom; y++) {
      if (binaryImage.cellGet(x, y)) {
        histogram[column]++;
      }
    }
    column++;
  }
  return histogram;
}

class _BackgroundOcrRequest {
  const _BackgroundOcrRequest({
    required this.rgbaBytes,
    required this.width,
    required this.height,
    required this.config,
    required this.characterDefinitionsJson,
    required this.supportedCharacters,
  });

  final TransferableTypedData rgbaBytes;
  final int width;
  final int height;
  final TextifyConfig config;
  final String characterDefinitionsJson;
  final String supportedCharacters;
}

class _BackgroundStepRequest {
  const _BackgroundStepRequest({
    required this.rgbaBytes,
    required this.width,
    required this.height,
    required this.kernelSize,
  });

  final TransferableTypedData rgbaBytes;
  final int width;
  final int height;
  final int kernelSize;
}
