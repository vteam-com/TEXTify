import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/models/int_rect.dart';

const int _lineSpacingFactor = 2;
const int _myDrawTextValue = 4;
const int _imageFromMatrixValue = 4;
const int _colorOffset = 16;
const int _imageFromMatrixValue2 = 0xFF;
const int _imageFromMatrixColorOffset = 8;
const int _pixelIndexOffset = 2;
const int _imageFromMatrixColorOffset2 = 0xFF;
const int _imageFromMatrixPixelIndexOffset = 3;
const int _imageFromMatrixColorOffset3 = 24;

/// Generates an image with the specified text drawn on it.
///
/// This function creates a white background image and draws the given text
/// using the provided font settings. The text is painted at the specified offset
/// or at (0, 0) if no offset is provided.
///
/// @param imageWidth The width of the generated image in pixels.
/// @param imageHeight The height of the generated image in pixels.
/// @param text The text to be drawn on the image.
/// @param fontFamily The font family to use for the text.
/// @param fontSize The font size for the text.
/// @param offset The offset where the text should be painted. If null, defaults to (0, 0).
/// @returns A Future that completes with the generated ui.Image.
Future<ui.Image> generateImageDrawText({
  required int imageWidth,
  required int imageHeight,
  required String text,
  required String fontFamily,
  required int fontSize,
  Offset? offset, // ignore: fcheck_dead_parameter
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas newCanvas = ui.Canvas(recorder);

  // Background color
  final ui.Paint paint = ui.Paint()..color = Colors.white;
  newCanvas.drawRect(
    ui.Rect.fromLTWH(0, 0, imageWidth.toDouble(), imageHeight.toDouble()),
    paint,
  );

  // Create TextPainter
  TextPainter textPainter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: Colors.black,
        fontSize: fontSize.toDouble(),
        fontWeight: FontWeight.bold,
        fontFamily: fontFamily,
      ),
    ),
    textDirection: TextDirection.ltr,
  );

  textPainter.layout();

  textPainter.paint(newCanvas, offset ?? Offset(0, 0));

  // Convert to Image
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(imageWidth, imageHeight);
  return image;
}

/// Creates a color image with one row per entry of [lines].
///
/// Each line is rendered with [textColor] on [backgroundColor] using
/// [fontFamily] and [fontSize]. The image is wide enough for the longest line.
/// It's used for creating sample images for testing and demonstration purposes.
///
/// @param backgroundColor The background color of the image
/// @param lines The lines of text to render, top to bottom
/// @param textColor The color of the text
/// @param fontFamily The font family to use for rendering
/// @param fontSize The font size to use
/// @return A future that completes with a ui.Image containing the rendered text
Future<ui.Image> createColorImageUsingTextPainter({
  required Color backgroundColor,
  required List<String> lines,
  required Color textColor,
  required String fontFamily,
  required int fontSize,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas newCanvas = ui.Canvas(recorder);

  final ui.Paint paint = ui.Paint();
  paint.color = backgroundColor;
  paint.style = ui.PaintingStyle.fill;

  const int letterSpacing = 4;
  const int padding = 20;

  final int longestLine = lines.fold(
    0,
    (int longest, String line) => max(longest, line.length),
  );
  final int imageWidth =
      padding + max(1, longestLine * (fontSize + letterSpacing));
  // Lines start every 2 font sizes; the last one needs 1 font size of height.
  final int imageHeight =
      padding + max(1, (_lineSpacingFactor * lines.length - 1) * fontSize);

  newCanvas.drawRect(
    ui.Rect.fromPoints(
      const ui.Offset(0.0, 0.0),
      ui.Offset(imageWidth.toDouble(), imageHeight.toDouble()),
    ),
    paint,
  );

  for (int i = 0; i < lines.length; i++) {
    final TextPainter textPainter = myDrawText(
      paint: paint,
      width: imageWidth,
      text: lines[i],
      color: textColor,
      fontSize: fontSize,
      fontFamily: fontFamily,
    );
    final double top = i == 0
        ? padding.toDouble()
        : (_lineSpacingFactor * i * fontSize).toDouble();
    textPainter.paint(newCanvas, Offset(padding.toDouble(), top));
  }

  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(imageWidth, imageHeight);
  return image;
}

/// Draws text using TextPainter with specified parameters.
///
/// This helper function creates a TextPainter with the given parameters and
/// layouts the text for painting on a canvas.
///
/// @param paint The paint object to use for drawing
/// @param color The color of the text
/// @param text The text to draw
/// @param fontSize The font size to use
/// @param fontFamily The font family to use
/// @param width The maximum width for text layout
/// @return A TextPainter configured with the specified parameters
TextPainter myDrawText({
  required Paint paint,
  required Color color,
  required String text,
  required int fontSize,
  required String fontFamily,
  required int width,
}) {
  paint.color = color;

  final TextPainter textPainter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        letterSpacing: _myDrawTextValue.toDouble(),
        fontSize: fontSize.toDouble(),
        fontFamily: fontFamily,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
  );

  textPainter.layout(maxWidth: width.toDouble());
  return textPainter;
}

/// Converts an artifact matrix into a UI image.
///
/// This function takes an Artifact matrix and converts it into a ui.Image
/// by mapping each cell's boolean value to a pixel (black for true, white for false).
///
/// @param matrix The artifact matrix to convert
/// @return A future that completes with a ui.Image representation of the matrix
Future<ui.Image> imageFromMatrix(Artifact matrix) async {
  final int width = matrix.cols;
  final int height = matrix.rows;
  final Uint8List pixels = Uint8List(width * height * _imageFromMatrixValue);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final int pixelIndex = (y * width + x) * 4;
      final bool value = matrix.cellGet(x, y);
      final int color = value ? 0xFF000000 : 0xFFFFFFFF;

      pixels[pixelIndex] =
          (color >> _colorOffset) & _imageFromMatrixValue2; // Red
      pixels[pixelIndex + 1] =
          (color >> _imageFromMatrixColorOffset) &
          _imageFromMatrixValue2; // Green
      pixels[pixelIndex + _pixelIndexOffset] =
          color & _imageFromMatrixColorOffset2; // Blue
      pixels[pixelIndex + _imageFromMatrixPixelIndexOffset] =
          (color >> _imageFromMatrixColorOffset3) &
          _imageFromMatrixValue2; // Alpha
    }
  }

  final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(
    pixels,
  );
  final ui.ImageDescriptor descriptor = ui.ImageDescriptor.raw(
    buffer,
    height: height,
    width: width,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final ui.Codec codec = await descriptor.instantiateCodec();
  final ui.FrameInfo frameInfo = await codec.getNextFrame();

  return frameInfo.image;
}

/// Converts an IntRect to a Rect with double values.
///
/// This utility function converts an integer-based rectangle to a floating-point
/// rectangle, which is needed for Flutter's UI rendering system.
///
/// @param intRect The integer rectangle to convert
/// @return A Rect with double values corresponding to the input rectangle
Rect intRectToRectDouble(IntRect intRect) {
  return Rect.fromLTWH(
    intRect.left.toDouble(),
    intRect.top.toDouble(),
    intRect.width.toDouble(),
    intRect.height.toDouble(),
  );
}
