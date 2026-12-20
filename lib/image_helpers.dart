/// This library is part of the Textify package.
/// Collection of utility functions for image processing and text extraction.
library;

import 'dart:typed_data';
import 'dart:ui';

/// Exports
export 'package:textify/models/int_rect.dart';

const int _bytesPerPixel = 4;
const int _grayscaleLevels = 256;
const int _grayscaleMidpoint = 128;
const int _maxChannelValue = 255;
const int _redChannelOffset = 0;
const int _greenChannelOffset = 1;
const int _blueChannelOffset = 2;
const int _alphaChannelOffset = 3;

const double _redLumaWeight = 0.299;
const double _greenLumaWeight = 0.587;
const double _blueLumaWeight = 0.114;

/// Converts a color image to a binary (black and white) image.
///
/// This preprocessing step simplifies the image for text recognition by
/// converting it to a binary format where text is represented as black pixels
/// on a white background.
///
/// The function works in three steps:
/// 1. Converts the color image to grayscale using weighted RGB values
/// 2. Applies optional contrast adjustment using the provided contrast parameter
/// 3. Applies adaptive thresholding to convert grayscale to binary
///
/// Parameters:
/// - [inputImage]: The source color image to convert.
/// - [contrast]: Optional contrast adjustment level. 0 means no adjustment,
///   positive values increase contrast, range typically 0-100.
///
/// Returns:
/// A ```Future<Image>``` containing the binary version of the input image.
Future<Image> imageToBlackOnWhite(
  final Image inputImage, {
  // Adjust contrast level (0 = normal, 100 = high contrast)
  double contrast = 0,
}) async {
  final int width = inputImage.width;
  final int height = inputImage.height;
  final Uint8List pixels = await imageToUint8List(inputImage);
  final Uint8List bwPixels = rgbaToBlackOnWhite(
    pixels,
    width,
    height,
    contrast: contrast,
  );

  // Convert Uint8List back to Image
  return await createImageFromPixels(bwPixels, width, height);
}

/// Converts raw RGBA pixels to binary (black and white) RGBA pixels.
///
/// This is the pixel-level core of [imageToBlackOnWhite], usable where no
/// [Image] is available (for example inside a background isolate):
/// 1. Converts each pixel to grayscale using weighted RGB values
/// 2. Applies optional contrast adjustment
/// 3. Applies adaptive (Otsu) thresholding to produce black or white pixels
///
/// Parameters:
/// - [pixels]: RGBA bytes, at least `width * height * 4` long. Extra bytes are
///   ignored.
/// - [width]: The width of the image in pixels.
/// - [height]: The height of the image in pixels.
/// - [contrast]: Optional contrast adjustment level. 0 means no adjustment.
///
/// Returns a new RGBA buffer of `width * height * 4` bytes where every pixel
/// is opaque black or opaque white.
///
/// Throws an [ArgumentError] when [pixels] is shorter than required.
Uint8List rgbaToBlackOnWhite(
  final Uint8List pixels,
  final int width,
  final int height, {
  double contrast = 0,
}) {
  if (width <= 0 || height <= 0) {
    return Uint8List(0);
  }
  final int requiredBytes = width * height * _bytesPerPixel;
  if (pixels.length < requiredBytes) {
    throw ArgumentError(
      'Invalid RGBA length: expected at least $requiredBytes, got ${pixels.length}.',
    );
  }

  // Calculate contrast factor
  final double factor = (259 * (contrast + 255)) / (255 * (259 - contrast));

  // Grayscale buffer (only the first width * height pixels are processed)
  final Uint8List outputPixels = Uint8List(requiredBytes);
  for (int i = 0; i < requiredBytes; i += _bytesPerPixel) {
    final int r = pixels[i + _redChannelOffset];
    final int g = pixels[i + _greenChannelOffset];
    final int b = pixels[i + _blueChannelOffset];
    // final int a = pixels[i + _alphaChannelOffset];

    // Calculate brightness using a weighted average
    int gray = (_redLumaWeight * r + _greenLumaWeight * g + _blueLumaWeight * b)
        .toInt();

    // Apply contrast adjustment
    gray = (factor * (gray - _grayscaleMidpoint) + _grayscaleMidpoint)
        .clamp(0, _maxChannelValue)
        .toInt();

    outputPixels[i + _redChannelOffset] = gray;
    outputPixels[i + _greenChannelOffset] = gray;
    outputPixels[i + _blueChannelOffset] = gray;
    outputPixels[i + _alphaChannelOffset] = _maxChannelValue; // Drop alpha
  }

  // Compute threshold dynamically
  final int threshold = computeAdaptiveThreshold(outputPixels, width, height);

  // Apply binary threshold
  final Uint8List bwPixels = Uint8List(requiredBytes);
  for (int i = 0; i < requiredBytes; i += _bytesPerPixel) {
    final int gray = outputPixels[i];
    final int newColor = (gray > threshold) ? _maxChannelValue : 0;

    bwPixels[i + _redChannelOffset] = newColor;
    bwPixels[i + _greenChannelOffset] = newColor;
    bwPixels[i + _blueChannelOffset] = newColor;
    bwPixels[i + _alphaChannelOffset] = _maxChannelValue; // Drop alpha
  }

  return bwPixels;
}

/// Computes an adaptive threshold for converting a grayscale image to black and white.
///
/// This function uses Otsu's method to select a threshold that maximizes the
/// between-class variance of foreground and background pixels. This is more stable
/// than a fixed offset for clean, digitally-rendered text.
///
/// Parameters:
/// - [pixels]: A list of grayscale pixel values.
/// - [width]: The width of the image in pixels.
/// - [height]: The height of the image in pixels.
///
/// Returns:
/// The computed adaptive threshold value (0..255).
int computeAdaptiveThreshold(Uint8List pixels, int width, int height) {
  assert(width != 0);
  assert(height != 0);
  final List<int> histogram = List<int>.filled(_grayscaleLevels, 0);
  int total = 0;
  int sumAll = 0;

  for (int i = 0; i < pixels.length; i += _bytesPerPixel) {
    final int gray = pixels[i];
    histogram[gray] += 1;
    total++;
    sumAll += gray;
  }

  if (total == 0) {
    return _grayscaleMidpoint;
  }

  int sumBackground = 0;
  int weightBackground = 0;
  double maxBetween = -1;
  int bestThreshold = _grayscaleMidpoint;

  for (int t = 0; t < _grayscaleLevels; t++) {
    weightBackground += histogram[t];
    if (weightBackground == 0) {
      continue;
    }

    final int weightForeground = total - weightBackground;
    if (weightForeground == 0) {
      break;
    }

    sumBackground += t * histogram[t];
    final int sumForeground = sumAll - sumBackground;

    final double meanBackground = sumBackground / weightBackground;
    final double meanForeground = sumForeground / weightForeground;
    final double between =
        weightBackground *
        weightForeground *
        (meanBackground - meanForeground) *
        (meanBackground - meanForeground);

    if (between > maxBetween) {
      maxBetween = between;
      bestThreshold = t;
    }
  }

  return bestThreshold;
}

/// Converts a [Image] to a [Uint8List] representation.
///
/// This function takes a [Image] and converts it to a [Uint8List] containing
/// the raw RGBA data of the image.
///
/// Parameters:
/// - [image]: The source image to be converted. Can be null.
///
/// Returns:
/// A [Future] that resolves to a [Uint8List] containing the raw RGBA data of the image.
/// If the input [image] is null or conversion fails, returns an empty [Uint8List].
Future<Uint8List> imageToUint8List(final Image image) async {
  final ByteData? data = await image.toByteData(
    format: ImageByteFormat.rawRgba,
  );
  return data?.buffer.asUint8List() ?? Uint8List(0);
}

/// Creates a new [Image] from a [Uint8List] of pixel data.
///
/// This function takes a [Uint8List] containing the pixel data, the [width],
/// and the [height] of the image, and creates a new [Image] from it.
///
/// Parameters:
/// - [pixels]: The [Uint8List] containing the pixel data.
/// - [width]: The width of the image.
/// - [height]: The height of the image.
///
/// Returns:
/// A [Future] that resolves to a [Image] created from the pixel data.
Future<Image> createImageFromPixels(
  final Uint8List pixels,
  final int width,
  final int height,
) async {
  // Create a new Image from the modified pixels
  final ImmutableBuffer buffer = await ImmutableBuffer.fromUint8List(pixels);

  // Create a new Image from the modified pixels
  final ImageDescriptor descriptor = ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: PixelFormat.rgba8888,
  );
  final Codec codec = await descriptor.instantiateCodec();
  final FrameInfo frameInfo = await codec.getNextFrame();

  return frameInfo.image;
}
