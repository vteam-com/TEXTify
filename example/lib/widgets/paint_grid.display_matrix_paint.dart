part of 'paint_grid.dart';

/// A custom painter that renders artifact matrices as visual representations.
///
/// This painter is used to display character definitions by rendering two
/// artifact matrices with different colors. When only one matrix is provided,
/// it's painted in blue. When both matrices are provided, the first is painted
/// in blue and the second in a semi-transparent yellow overlay.
class DisplayMatrixPaint extends CustomPainter {
  DisplayMatrixPaint({required this.matrix1, this.matrix2, this.pixelSize = 1});

  /// The first artifact matrix to be painted (typically representing one color layer)
  final Artifact matrix1;

  /// The second artifact matrix to be painted (typically representing another color layer)
  final Artifact? matrix2;

  /// The size of each pixel in the display
  final double pixelSize;

  @override
  void paint(Canvas canvas, Size size) {
    // Paints the bands and artifacts on the canvas in their original positions.
    if (this.matrix2 == null) {
      paintMatrix(canvas, Colors.blue, 0, 0, matrix1, pixelSize: pixelSize);
    } else {
      paintOverlay(canvas, 0, 0, matrix1, matrix2!, pixelSize);
    }
  }

  @override
  bool shouldRepaint(DisplayMatrixPaint oldDelegate) =>
      oldDelegate.matrix1 != matrix1 ||
      oldDelegate.matrix2 != matrix2 ||
      oldDelegate.pixelSize != pixelSize;
}
