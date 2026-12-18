import 'package:material_ui/material_ui.dart';

const double _containerHeight = 400;
const double _edgeInsetsOnlyTop = 13;
const double _edgeInsetsOnlyBottom = 3;
const double _edgeInsetsAllValue = 2;
const double _borderRadiusCircularRadius = 8.0;
const int _withAlphaA = 100;
const int _panelStepContentWithAlphaA = 150;
const double _buildExpansionPanelEdgeInsetsAllValue = 8.0;
const double _edgeInsetsOnlyLeft = 8.0;
const double _edgeInsetsOnlyRight = 8.0;
const double _textStyleFontSize = 20;

/// Content widget for panel step.
///
/// Displays the content of a panel step with top, center and bottom widgets.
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
      children: [
        ?left,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?top,
              Container(
                height: _containerHeight,
                margin: const EdgeInsets.only(
                  top: _edgeInsetsOnlyTop,
                  bottom: _edgeInsetsOnlyBottom,
                ),
                padding: const EdgeInsets.all(_edgeInsetsAllValue),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    _borderRadiusCircularRadius,
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.grey.shade900.withAlpha(_withAlphaA),
                      Colors.black.withAlpha(_panelStepContentWithAlphaA),
                    ],
                  ),
                ),
                child: Center(child: center ?? Text('Working...')),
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

ExpansionPanel buildExpansionPanel({
  required BuildContext context,
  required String titleLeft,
  required String titleCenter,
  required bool isExpanded,
  required Widget content,
}) {
  final ColorScheme colorScheme = Theme.of(context).colorScheme;

  return ExpansionPanel(
    backgroundColor: colorScheme.primaryContainer,
    canTapOnHeader: true,
    isExpanded: isExpanded,
    headerBuilder: (BuildContext context, bool isExpanded) =>
        buildPanelHeader(titleLeft, titleCenter, ''),
    // Use Material (not a colored Container) so descendant ListTiles can paint
    // their ink splashes and background on it.
    body: Material(
      color: colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(_buildExpansionPanelEdgeInsetsAllValue),
        child: isExpanded ? content : SizedBox(),
      ),
    ),
  );
}

Widget buildPanelHeader(String left, String center, String right) {
  return Padding(
    padding: const EdgeInsets.only(
      left: _edgeInsetsOnlyLeft,
      right: _edgeInsetsOnlyRight,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Expanded(
          child: Text(
            left,
            textAlign: TextAlign.left,
            style: const TextStyle(fontSize: _textStyleFontSize),
          ),
        ),
        Expanded(
          child: Text(
            center,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: _textStyleFontSize),
          ),
        ),
        Expanded(
          child: Text(
            right,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: _textStyleFontSize),
          ),
        ),
      ],
    ),
  );
}
