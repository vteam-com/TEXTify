import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify_dashboard/widgets/paint_grid.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _displayArtifactValue = 4.0;
const double _borderRadiusCircularRadius = 4;
const double _edgeInsetsOnlyBottom = 8;

/// A widget that displays an artifact with its details.
class DisplayArtifact extends StatelessWidget {
  const DisplayArtifact({super.key, required this.artifact})
    : showHistogram = false,
      pixelSize = _displayArtifactValue;
  final Artifact artifact;
  final double pixelSize;
  final bool showHistogram;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Artifact visualization
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.withAlpha(kTranslucentAlpha)),
            borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
          ),
          margin: const EdgeInsets.only(bottom: _edgeInsetsOnlyBottom),
          child: SizedBox(
            width: artifact.cols * pixelSize,
            height: artifact.rows * pixelSize,
            child: CustomPaint(
              painter: _ArtifactPainter(
                artifact: artifact,
                showHistogram: showHistogram,
                pixelSize: pixelSize,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ArtifactPainter extends CustomPainter {
  const _ArtifactPainter({
    required this.artifact,
    required this.showHistogram,
    required this.pixelSize,
  });

  final Artifact artifact;
  final bool showHistogram;
  final double pixelSize;

  @override
  void paint(Canvas canvas, Size size) {
    final Color color = artifact.needsInspection
        ? Colors.red
        : artifact.wasPartOfSplit
        ? Colors.lightGreenAccent
        : Colors.blue.shade300;

    paintMatrix(
      canvas,
      color,
      0,
      0,
      showHistogram ? histogramHorizontalArtifact(artifact) : artifact,
      pixelSize: pixelSize,
    );
  }

  @override
  bool shouldRepaint(_ArtifactPainter oldDelegate) =>
      oldDelegate.artifact != artifact ||
      oldDelegate.showHistogram != showHistogram ||
      oldDelegate.pixelSize != pixelSize;
}
