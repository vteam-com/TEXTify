import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const double _customInteractiveViewerValue = 0.01;
const double _customInteractiveViewerValue2 = 50.0;

enum ViewAs { blackAndWhite, region, artifacts, characters }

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

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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

class CustomInteractiveViewer extends StatefulWidget {
  const CustomInteractiveViewer({
    super.key,
    required this.child,
    this.transformationController,
  }) : constrained = false,
       minScale = _customInteractiveViewerValue,
       maxScale = _customInteractiveViewerValue2;
  final Widget child;
  final bool constrained;
  final double maxScale;
  final double minScale;
  final TransformationController? transformationController;
  @override
  CustomInteractiveViewerState createState() => CustomInteractiveViewerState();
}

class CustomInteractiveViewerState extends State<CustomInteractiveViewer> {
  bool _isPanning = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        if (event.buttons == kPrimaryButton) {
          setState(() {
            _isPanning = true;
          });
        }
      },
      onPointerUp: (event) {
        setState(() {
          _isPanning = false;
        });
      },
      child: InteractiveViewer(
        transformationController: widget.transformationController,
        panEnabled: _isPanning,
        scaleEnabled: true,
        panAxis: PanAxis.free,
        constrained: widget.constrained,
        minScale: widget.minScale,
        maxScale: widget.maxScale,
        child: widget.child,
      ),
    );
  }
}
