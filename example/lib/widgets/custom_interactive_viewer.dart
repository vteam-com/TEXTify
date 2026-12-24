import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

const double _customInteractiveViewerValue = 0.01;

const double _customInteractiveViewerValue2 = 50.0;

/// Custom interactive viewer widget.
///
/// Fills the space it is given and first shows the whole [child] in it: a
/// child larger than that space is scaled down to fit, a smaller one keeps its
/// size. Zooming and panning start from there.
class CustomInteractiveViewer extends StatefulWidget {
  const CustomInteractiveViewer({
    super.key,
    required this.child,
    this.transformationController,
  }) : constrained = true,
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
    return SizedBox.expand(
      child: Listener(
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) {
            setState(() {
              _isPanning = true;
            });
          }
        },
        onPointerUp: (_) {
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
          child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
        ),
      ),
    );
  }
}
