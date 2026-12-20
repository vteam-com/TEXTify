import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_analysis.dart';
part 'paint_grid.display_matrix_paint.dart';

const int _withAlphaA = 50;
const int _paintOverlayWithAlphaA = 130;

/// A widget that displays a matrix of pixels using two different color layers.
///
/// This widget is used to visualize character definitions by displaying them as
/// matrices of pixels with different colors for each layer. It uses the
/// [DisplayMatrixPaint] custom painter to render the visual representation.
class DisplayMatrix extends StatelessWidget {
  const DisplayMatrix({
    super.key,
    required this.matrix1,
    this.matrix2,
    this.pixelSize = 1,
  });

  /// The first artifact matrix (typically representing one color layer)
  final Artifact matrix1;

  /// The second artifact matrix (typically representing another color layer)
  final Artifact? matrix2;

  /// The size of each pixel in the display
  final double pixelSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: matrix1.cols * pixelSize,
      height: matrix1.rows * pixelSize,
      child: CustomPaint(
        painter: DisplayMatrixPaint(
          matrix1: matrix1,
          matrix2: matrix2,
          pixelSize: pixelSize,
        ),
      ),
    );
  }
}

/// Creates a new Artifact representing the horizontal histogram of [artifact].
///
/// The horizontal histogram visualizes the count of true cells in each column
/// as a vertical bar. The resulting artifact has the same dimensions as the
/// original, with each column filled from the bottom up based on the count of
/// true cells.
Artifact histogramHorizontalArtifact(Artifact artifact) {
  int width = artifact.cols;

  // Step 1: Compute vertical projection (count active pixels per column)
  List<int> histogram = artifact.getHistogramHorizontal();

  // Step 2: Create an empty matrix for the projection
  Artifact result = Artifact(artifact.cols, artifact.rows);

  // Step 3: Fill the matrix from the bottom up based on the projection counts
  for (int x = 0; x < width; x++) {
    for (int y = 0; y < histogram[x]; y++) {
      result.cellSet(x, artifact.rows - 1 - y, true);
    }
  }

  return result;
}

/// Paints the [matrix] artifact on the [canvas].
///
/// Each cell is drawn as a square of [pixelSize]: "on" cells are filled with
/// [pixelColor], "off" cells with [background] (defaults to translucent white).
///
/// Parameters:
///   - `canvas`: The [Canvas] to draw on.
///   - `pixelColor`: The color used for "on" cells.
///   - `startX`: The starting X coordinate for drawing.
///   - `startY`: The starting Y coordinate for drawing.
///   - `matrix`: The [Artifact] to draw.
///   - `pixelSize`: The size of each cell (default: 1).
///   - `background`: Optional color for "off" cells.
void paintMatrix(
  Canvas canvas,
  Color pixelColor,
  int startX,
  int startY,
  Artifact matrix, {
  double pixelSize = 1,
  Color? background,
}) {
  final double gapForOn = pixelSize * (10 / 100); // 10%
  final double gapForOff = gapForOn * 2; // 20%
  final double sizeForOn = pixelSize - (gapForOn * 2);
  final double sizeForOff = pixelSize - (gapForOff * 2);
  background ??= Colors.white.withAlpha(_withAlphaA);

  final paintBackground = Paint();
  paintBackground.style = PaintingStyle.fill;
  paintBackground.color = background;

  final paintForeground = Paint();
  paintForeground.style = PaintingStyle.fill;
  paintForeground.color = pixelColor;

  final int rows = matrix.rows;
  final int cols = matrix.cols;

  for (int x = 0; x < cols; x++) {
    final double xPos = startX + x.toDouble();
    for (int y = 0; y < rows; y++) {
      final double yPos = startY + y.toDouble();
      if (matrix.cellGet(x, y)) {
        canvas.drawRect(
          Rect.fromLTWH(
            xPos * pixelSize + gapForOn,
            yPos * pixelSize + gapForOn,
            sizeForOn,
            sizeForOn,
          ),
          paintForeground,
        );
      } else {
        canvas.drawRect(
          Rect.fromLTWH(
            xPos * pixelSize + gapForOff,
            yPos * pixelSize + gapForOff,
            sizeForOff,
            sizeForOff,
          ),
          paintBackground,
        );
      }
    }
  }
}

/// Paints an overlay of two matrix artifacts on the canvas.
///
/// This method draws two matrix artifacts on the provided [Canvas] with different
/// colors to distinguish between them. It first draws the first matrix in blue,
/// then overlays the second matrix in yellow with transparency.
///
/// Parameters:
///   - `canvas`: The [Canvas] to draw on.
///   - `startX`: The starting X coordinate for drawing.
///   - `startY`: The starting Y coordinate for drawing.
///   - `matrix1`: The first artifact matrix to draw (in blue).
///   - `matrix2`: The second artifact matrix to draw (in yellow with transparency).
///   - `pixelSize`: The size of each pixel in the display (default: 1.0).
void paintOverlay(
  Canvas canvas,
  int startX,
  int startY,
  Artifact matrix1,
  Artifact matrix2, [
  double pixelSize = 1,
]) {
  paintMatrix(
    canvas,
    Colors.blue,
    startX,
    startY,
    matrix1,
    pixelSize: pixelSize,
  );
  paintMatrix(
    canvas,
    Colors.yellow.withAlpha(_paintOverlayWithAlphaA),
    startX,
    startY,
    matrix2,
    pixelSize: pixelSize,
    background: Colors.transparent,
  );
}
