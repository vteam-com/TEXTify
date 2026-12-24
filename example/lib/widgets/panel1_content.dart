import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _containerHeight = 400;
const double _edgeInsetsOnlyTop = 13;
const double _edgeInsetsOnlyBottom = 3;
const double _edgeInsetsAllValue = 2;
const int _panelStepContentWithAlphaA = 150;
const double _buildExpansionPanelEdgeInsetsAllValue = 8.0;
const double _edgeInsetsOnlyLeft = 8.0;
const double _edgeInsetsOnlyRight = 8.0;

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
              ?bottom,
            ],
          ),
        ),
        ?right,
      ],
    );
  }
}

/// Builds one of the dashboard's expansion panels around [content].
///
/// A collapsed panel drops its [content], which is built again from scratch
/// when the panel is expanded, unless [keepContentWhenCollapsed] is true: then
/// the content stays alive while hidden, so that work it started (such as
/// producing the source image) still completes and reports its result.
ExpansionPanel buildExpansionPanel({
  required BuildContext context,
  required String titleLeft,
  required String titleCenter,
  required bool isExpanded,
  required Widget content,
  bool isBusy = false,
  bool keepContentWhenCollapsed = false,
}) {
  final ColorScheme colorScheme = Theme.of(context).colorScheme;

  return ExpansionPanel(
    backgroundColor: colorScheme.primaryContainer,
    canTapOnHeader: true,
    isExpanded: isExpanded,
    headerBuilder: (_, _) =>
        buildPanelHeader(titleLeft, titleCenter, '', isBusy: isBusy),
    // Use Material (not a colored Container) so descendant ListTiles can paint
    // their ink splashes and background on it.
    body: Material(
      color: colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(_buildExpansionPanelEdgeInsetsAllValue),
        child: isExpanded || keepContentWhenCollapsed
            ? content
            : const SizedBox(),
      ),
    ),
  );
}

/// Builds the panel header with left, center and right titles.
///
/// This method creates a header widget for an expansion panel with three text
/// sections. When [isBusy] is true, an animated activity indicator replaces
/// the [right] text to show that the panel's content is being recomputed.
Widget buildPanelHeader(
  String left,
  String center,
  String right, {
  bool isBusy = false,
}) {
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
            style: const TextStyle(fontSize: kTitleFontSize),
          ),
        ),
        Expanded(
          child: Text(
            center,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: kTitleFontSize),
          ),
        ),
        Expanded(
          child: isBusy
              ? const Align(
                  alignment: Alignment.centerRight,
                  child: CupertinoActivityIndicator(),
                )
              : Text(
                  right,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: kTitleFontSize),
                ),
        ),
      ],
    ),
  );
}
