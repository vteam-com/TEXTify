part of 'paint_grid.dart';

class DisplayMatrixPaint extends CustomPainter {
  DisplayMatrixPaint({required this.matrix1, this.matrix2, this.pixelSize = 1});

  final Artifact matrix1;
  final Artifact? matrix2;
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
  bool shouldRepaint(DisplayMatrixPaint oldDelegate) => false;
}
