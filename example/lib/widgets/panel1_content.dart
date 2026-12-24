import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _edgeInsetsOnlyTop = 13;
const double _edgeInsetsOnlyBottom = 3;
const double _edgeInsetsAllValue = 2;
const int _panelStepContentWithAlphaA = 150;

/// Content widget for panel step.
///
/// Displays the content of a panel step with top, center and bottom widgets.
/// The [center] frame takes all the height that [top] and [bottom] leave.
class PanelStepContent extends StatelessWidget {
  const PanelStepContent({super.key, this.top, this.center, this.bottom})
    : left = null,
      right = null;
  final Widget? bottom;
  final Widget? center;
  final Widget? left;
  final Widget? right;
  final Widget? top;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?left,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?top,
              Expanded(
                child: Container(
                  margin: const EdgeInsets.only(
                    top: _edgeInsetsOnlyTop,
                    bottom: _edgeInsetsOnlyBottom,
                  ),
                  padding: const EdgeInsets.all(_edgeInsetsAllValue),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(kBorderRadius),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.grey.shade900.withAlpha(kTranslucentAlpha),
                        Colors.black.withAlpha(_panelStepContentWithAlphaA),
                      ],
                    ),
                  ),
                  child: Center(child: center ?? Text('Working...')),
                ),
              ),
              ?bottom,
            ],
          ),
        ),
        ?right,
      ],
    );
  }
}
