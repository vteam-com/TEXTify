import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/models/int_rect.dart';

const int _toDoubleFactor = 2;
const int _createColorImageUsingTextPainterToDoubleFactor = 4;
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

Future<ui.Image> createColorImageUsingTextPainter({
  required Color backgroundColor,
  // text 1
  required String text1,
  required Color textColor1,
  // text 2
  required String text2,
  required Color textColor2,
  // text 3
  required String text3,
  required Color textColor3,
  // Font
  required String fontFamily,
  required int fontSize,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas newCanvas = ui.Canvas(recorder);

  final ui.Paint paint = ui.Paint();
  paint.color = backgroundColor;
  paint.style = ui.PaintingStyle.fill;

  const letterSpacing = 4;

  final int maxWidthLine1 = text1.length * (fontSize + letterSpacing);
  final int maxWidthLine2 = text2.length * (fontSize + letterSpacing);
  final int maxWidthLine3 = text2.length * (fontSize + letterSpacing);

  const int padding = 20;
  final int imageWidth =
      padding + max(1, max(max(maxWidthLine1, maxWidthLine2), maxWidthLine3));
  final int imageHeight = padding + (5 * fontSize);

  newCanvas.drawRect(
    ui.Rect.fromPoints(
      const ui.Offset(0.0, 0.0),
      ui.Offset(imageWidth.toDouble(), imageHeight.toDouble()),
    ),
    paint,
  );

  // Line 1
  TextPainter textPainter = myDrawText(
    paint: paint,
    width: imageWidth,
    text: text1,
    color: textColor1,
    fontSize: fontSize,
    fontFamily: fontFamily,
  );
  textPainter.paint(newCanvas, Offset(padding.toDouble(), padding.toDouble()));

  // Line 2
  TextPainter textPainter2 = myDrawText(
    paint: paint,
    width: imageWidth,
    text: text2,
    color: textColor2,
    fontSize: fontSize,
    fontFamily: fontFamily,
  );
  textPainter2.paint(
    newCanvas,
    Offset(padding.toDouble(), _toDoubleFactor * fontSize.toDouble()),
  );

  // Line 3
  TextPainter textPainter3 = myDrawText(
    paint: paint,
    width: imageWidth,
    text: text3,
    color: textColor3,
    fontSize: fontSize,
    fontFamily: fontFamily,
  );
  textPainter3.paint(
    newCanvas,
    Offset(
      padding.toDouble(),
      _createColorImageUsingTextPainterToDoubleFactor * fontSize.toDouble(),
    ),
  );

  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(imageWidth, imageHeight);
  return image;
}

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

Rect intRectToRectDouble(IntRect intRect) {
  return Rect.fromLTWH(
    intRect.left.toDouble(),
    intRect.top.toDouble(),
    intRect.width.toDouble(),
    intRect.height.toDouble(),
  );
}
