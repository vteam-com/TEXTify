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

/// Builds an interactive image viewer widget.
///
/// This function creates a [CustomInteractiveViewer] that allows users to
/// zoom and pan the displayed image. It wraps the provided [child] widget
/// with transformation capabilities.
///
/// Parameters:
///   - `imageToDisplay`: The UI image to be displayed within the interactive viewer.
///   - `transformationController`: The controller managing the transformation
///     state for the viewer.
///   - `placeholder`: Shown instead when `imageToDisplay` is null.
///
/// Returns:
///   A widget that displays the image within an interactive viewer.
Widget buildInteractiveImageViewer(
  ui.Image? imageToDisplay,
  TransformationController? transformationController, {
  Widget placeholder = const SizedBox(),
}) {
  if (imageToDisplay == null) {
    return placeholder;
  }
  return CustomInteractiveViewer(
    transformationController: transformationController,
    child: ImageViewer(image: imageToDisplay),
  );
}
