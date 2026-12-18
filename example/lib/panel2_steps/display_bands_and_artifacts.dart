import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact_serialize.dart';
import 'package:textify/band.dart';
import 'package:textify/models/int_rect.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/widgets/display_artifact.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/paint_artifact.dart';

const double _sizedBoxWidth = 400;
const double _rowSpacing = 40;
const double _columnSpacing = 10;
const double _textStyleFontSize = 20;
const int _matchingScoreFactor = 100;
const double _maxHeightOffset = 100;

const int offsetX = 00;
const int offsetY = 14;

/// Widget for displaying bands and artifacts.
///
/// Shows the results of OCR processing including bands, artifacts, and character information.
class DisplayBandsAndArtifacts extends StatefulWidget {
  const DisplayBandsAndArtifacts({
    super.key,
    required this.textify,
    required this.viewAs,
    required this.showRegions,
    required this.showHistogram,
  });
  final bool showHistogram;
  final bool showRegions;
  final Textify textify;
  final ViewAs viewAs;
  @override
  State<DisplayBandsAndArtifacts> createState() =>
      _DisplayBandsAndArtifactsState();
}

class _DisplayBandsAndArtifactsState extends State<DisplayBandsAndArtifacts> {
  @override
  Widget build(BuildContext context) {
    int maxWidth = 0;
    int maxHeight = 0;

    for (final Band band in widget.textify.bands.list) {
      if (band.artifacts.isNotEmpty) {
        late IntRect rect;
        if (widget.viewAs == ViewAs.characters) {
          rect = band.rectangleAdjusted;
        } else {
          rect = band.rectangleOriginal;
        }
        maxWidth = max(maxWidth, rect.right + offsetX);
        maxHeight = max(maxHeight, rect.bottom + offsetY);
      }
    }

    return SizedBox(
      width: maxWidth.toDouble(),
      height: maxHeight + _maxHeightOffset,
      child: GestureDetector(
        onTapDown: _handleTapDown,
        child: CustomPaint(
          key: Key(widget.textify.processEnd.toString()),
          painter: PaintArtifacts(
            textify: widget.textify,
            viewAs: widget.viewAs,
            showRegions: widget.showRegions,
            showHistogram: widget.showHistogram,
          ),
          size: Size(maxWidth.toDouble(), maxHeight.toDouble()),
        ),
      ),
    );
  }

  void _handleTapDown(TapDownDetails details) {
    final IntOffset localPosition = IntOffset(
      details.localPosition.dx.toInt(),
      details.localPosition.dy.toInt(),
    );

    for (final band in widget.textify.bands.list) {
      for (final artifact in band.artifacts) {
        final IntRect rect = widget.viewAs == ViewAs.characters
            ? artifact.rectAdjusted
            : artifact.rectFound;

        if (rect.containsOffset(localPosition)) {
          _showArtifactDetails(artifact);
          break;
        }
      }
    }
  }

  void _showArtifactDetails(Artifact artifact) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Artifact ${artifact.matchingCharacterDescription}'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: _sizedBoxWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: _rowSpacing,
              children: [
                DisplayArtifact(artifact: artifact),
                Column(
                  spacing: _columnSpacing,
                  children: [
                    // Artifact details
                    Text(
                      '"${artifact.matchingCharacter}"',
                      style: TextStyle(fontSize: _textStyleFontSize),
                    ),
                    Text(
                      'Score: ${(artifact.matchingScore * _matchingScoreFactor).toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: _textStyleFontSize),
                    ),
                    Text(
                      'Position: ${artifact.locationFound.x}, ${artifact.locationFound.y}',
                    ),
                    Text('Size: ${artifact.cols} × ${artifact.rows}'),
                    if (artifact.needsInspection)
                      Text(
                        'Needs Inspection',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    if (artifact.wasPartOfSplit)
                      const Text(
                        'Was Split',
                        style: TextStyle(color: Colors.green),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
