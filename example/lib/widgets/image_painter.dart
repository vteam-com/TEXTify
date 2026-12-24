import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Widget for painting images.
///
/// Provides functionality to draw and paint images with various effects.
class ImagePainter extends CustomPainter {
  ImagePainter(this.image);

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: image,
      fit: BoxFit.contain,
    );
  }

  /// Repaints when given another image, even one of the same size: a new
  /// image of the same size does not trigger a layout, so without this the
  /// previous image would stay on screen.
  @override
  bool shouldRepaint(ImagePainter oldDelegate) => oldDelegate.image != image;
}
