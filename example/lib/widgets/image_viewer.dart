import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:textify_dashboard/widgets/custom_interactive_viewer.dart';
import 'package:textify_dashboard/widgets/image_painter.dart';

enum ViewAs { blackAndWhite, region, artifacts, characters }

/// Widget for viewing images.
///
/// Provides a viewer for displaying images with zoom and pan capabilities.
class ImageViewer extends StatelessWidget {
  const ImageViewer({super.key, required this.image});

  final ui.Image image;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ImagePainter(image),
      size: Size(image.width.toDouble(), image.height.toDouble()),
    );
  }
}

Widget buildInteractiveImageViewer(
  ui.Image? imageToDisplay,
  TransformationController? transformationController,
) {
  if (imageToDisplay == null) {
    return const SizedBox();
  }
  return CustomInteractiveViewer(
    transformationController: transformationController,
    child: ImageViewer(image: imageToDisplay),
  );
}
