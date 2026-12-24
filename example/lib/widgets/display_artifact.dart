import 'package:material_ui/material_ui.dart';
import 'package:textify/band.dart';
import 'package:textify/models/int_rect.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/generate_image.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/paint_grid.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _defaultFontSize = 10;
const int _lengthFactor = 2;
const int _yOffset = 8;
const double _drawTextFontSize = 8;
const int _xOffset = 2;
const int _paintArtifactsInRowYOffset = 2;
const int _topOffset = 20;

/// Widget for displaying artifacts.
///
/// Renders artifacts and character information on an image.
class PaintArtifacts extends CustomPainter {
  PaintArtifacts({
    required this.textify,
    required this.viewAs,
    required this.showRegions,
    required this.showHistogram,
  });

  final Textify textify;
  final ViewAs viewAs;
  final bool showRegions;
  final bool showHistogram;

  @override
  void paint(Canvas canvas, Size size) {
    for (final Band band in textify.bands.list) {
      if (showRegions) {
        _paintBand(
          canvas: canvas,
          title: _getBandTitle(band),
          rect: Band.getBoundingBox(
            band.artifacts,
            useAdjustedRect: viewAs == ViewAs.characters,
          ),
          backgroundColor: Colors.black,
        );
      }
      if (viewAs == ViewAs.artifacts) {
        _paintArtifactsExactlyWhereTheyAreFound(
          canvas: canvas,
          artifacts: band.artifacts,
          showHistogram: showHistogram,
        );
      } else {
        _paintArtifactsInRow(
          canvas: canvas,
          artifacts: band.artifacts,
          showHistogram: showHistogram,
        );
      }
    }
  }

  /// Repaints for a new OCR result or when a display option changes.
  @override
  bool shouldRepaint(PaintArtifacts oldDelegate) =>
      oldDelegate.textify != textify ||
      oldDelegate.viewAs != viewAs ||
      oldDelegate.showRegions != showRegions ||
      oldDelegate.showHistogram != showHistogram;

  /// Draws a rectangle with a background color and a border on the given canvas.
  ///
  /// Parameters:
  /// - [canvas]: The canvas on which to draw the rectangle.
  /// - [bandRect]: The [Rect] defining the position and size of the rectangle.
  /// - [backgroundColor]: The [Color] to fill the rectangle with.
  /// - [borderColor]: The [Color] of the rectangle's border.
  /// - [borderWidth]: The width of the border. Defaults to 2.0.
  void _drawRectangle(
    Canvas canvas,
    IntRect bandRect,
    Color backgroundColor,
    Color borderColor,
  ) {
    // Draw the filled rectangle
    final Paint fillPaint = Paint();
    fillPaint.color = backgroundColor;
    fillPaint.isAntiAlias = false;
    canvas.drawRect(intRectToRectDouble(bandRect), fillPaint);

    // Draw the border
    final Paint borderPaint = Paint();
    borderPaint.color = borderColor;
    borderPaint.style = PaintingStyle.stroke;
    borderPaint.strokeWidth = 1.0;
    borderPaint.isAntiAlias = false;
    canvas.drawRect(intRectToRectDouble(bandRect), borderPaint);
  }

  /// Draws text on the canvas at the specified position.
  ///
  /// This method renders text information on a canvas at the given coordinates.
  /// It uses a specific font size and text alignment for displaying artifact
  /// information such as character labels or identification numbers.
  ///
  /// Parameters:
  ///   - [canvas]: The canvas on which to draw the text.
  ///   - [x]: The x-coordinate of the text position.
  ///   - [y]: The y-coordinate of the text position.
  ///   - [text]: The text string to render.
  ///   - [fontSize]: The font size for the text (defaults to _defaultFontSize).
  ///   - [textAlign]: The alignment of the text (defaults to TextAlign.left).
  void _drawText(
    Canvas canvas,
    int x,
    int y,
    String text, [
    double fontSize = _defaultFontSize,
    TextAlign textAlign = TextAlign.left,
  ]) {
    // Draw information about the band
    final textSpan = TextSpan(
      text: text,
      style: TextStyle(color: Colors.white, fontSize: fontSize),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(x.toDouble(), y.toDouble()));
  }

  String _getBandTitle(Band band) {
    int id = textify.bands.list.indexOf(band) + 1;
    return '#$id$band';
  }

  /// Paints artifacts in a row layout.
  ///
  /// This method displays a list of artifacts in a horizontal row format.
  /// Each artifact is painted with its corresponding color and label, showing
  /// identification numbers and character information. It can optionally show
  /// histogram information for each artifact.
  ///
  /// Parameters:
  ///   - [canvas]: The canvas on which to paint the artifacts.
  ///   - [artifacts]: List of artifacts to display in row format.
  ///   - [showHistogram]: Whether to show histogram information (defaults to false).
  void _paintArtifactsInRow({
    required Canvas canvas,
    required List<Artifact> artifacts,
    required bool showHistogram,
  }) {
    List<Color> colors = [Colors.blue.shade300, Colors.green.shade300];

    // artifact in that band
    int id = 1;
    for (final Artifact artifact in artifacts) {
      paintMatrix(
        canvas,
        artifact.wasPartOfSplit
            ? Colors.limeAccent
            : colors[id % colors.length],
        artifact.rectAdjusted.left.toInt(),
        artifact.rectAdjusted.top.toInt(),
        showHistogram ? histogramHorizontalArtifact(artifact) : artifact,
        background: artifact.matchingCharacter == ' ' ? Colors.grey : null,
      );

      _drawText(
        canvas,
        artifact.rectAdjusted.topCenter.x -
            (id.toString().length * _lengthFactor),
        artifact.rectAdjusted.topCenter.y - _yOffset,
        id.toString(),
        _drawTextFontSize,
        TextAlign.left,
      );

      _drawText(
        canvas,
        artifact.rectAdjusted.bottomCenter.x - _xOffset,
        artifact.rectAdjusted.bottomCenter.y - _paintArtifactsInRowYOffset,
        artifact.matchingCharacter,
        _drawTextFontSize,
        TextAlign.center,
      );
      id++;
    }
  }

  /// Paints artifacts exactly where they are found.
  ///
  /// This method displays artifacts at their actual locations within the image.
  /// Each artifact is painted with its corresponding color and can be displayed
  /// with histogram information if requested. It uses a rainbow color scheme for
  /// differentiating between various artifacts.
  ///
  /// Parameters:
  ///   - [canvas]: The canvas on which to paint the artifacts.
  ///   - [artifacts]: List of artifacts to display at their actual positions.
  ///   - [showHistogram]: Whether to show histogram information (defaults to false).
  void _paintArtifactsExactlyWhereTheyAreFound({
    required Canvas canvas,
    required List<Artifact> artifacts,
    required bool showHistogram,
  }) {
    // Rainbow colors
    List<Color> colors = [
      Colors.red.shade200,
      Colors.orange.shade200,
      Colors.yellow.shade200,
      Colors.green.shade200,
      Colors.blue.shade200,
      Colors.indigo.shade200,
      Colors.deepPurple.shade200, // Using deepPurple as it's closer to violet
    ];

    // artifact in that band
    int index = 0;
    for (Artifact artifact in artifacts) {
      Color color = colors[index++ % colors.length];
      if (artifact.needsInspection) {
        color = Colors.red;
      }
      if (artifact.wasPartOfSplit) {
        color = Colors.white;
      }

      paintMatrix(
        canvas,
        color,
        artifact.rectFound.left.toInt(),
        artifact.rectFound.top.toInt(),
        showHistogram ? histogramHorizontalArtifact(artifact) : artifact,
      );
    }
  }

  /// Paints a band with title and background.
  ///
  /// This method draws a rectangular region on the canvas with a specified
  /// background color and border. It also displays a title text above the region,
  /// providing context about the band being displayed.
  ///
  /// Parameters:
  ///   - [canvas]: The canvas on which to draw the band.
  ///   - [title]: The title text to display above the band.
  ///   - [rect]: The rectangular area defining the band's position and size.
  ///   - [backgroundColor]: The background color for the band.
  void _paintBand({
    required Canvas canvas,
    required String title,
    required IntRect rect,
    required Color backgroundColor,
  }) {
    // main region in blue
    _drawRectangle(
      canvas,
      rect,
      backgroundColor,
      Colors.white.withAlpha(kTranslucentAlpha),
    );

    // information about the band
    if (title.isNotEmpty) {
      _drawText(canvas, rect.left, rect.top - _topOffset, title);
    }
  }
}
