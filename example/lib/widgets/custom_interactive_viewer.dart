import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const double _customInteractiveViewerValue = 0.01;

const double _customInteractiveViewerValue2 = 50.0;

/// Custom interactive viewer widget.
///
/// Provides an interactive image viewer with zoom and pan capabilities.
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
  State<CustomInteractiveViewer> createState() =>
      _CustomInteractiveViewerState();
}

class _CustomInteractiveViewerState extends State<CustomInteractiveViewer> {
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
