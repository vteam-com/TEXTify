import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _panelBorderRadius = 13;

/// A titled, collapsible card holding one stage of the dashboard.
///
/// The header shows [title], a one-line [summary] of the content (or an
/// activity indicator while [isBusy]) and toggles the panel when tapped.
///
/// A collapsed panel drops its [child], which is built again from scratch when
/// the panel is expanded, unless [keepContentWhenCollapsed] is true: then the
/// child stays alive while hidden, so that work it started (such as producing
/// the source image) still completes and reports its result.
class DashboardPanel extends StatelessWidget {
  /// Creates a dashboard panel around [child].
  const DashboardPanel({
    super.key,
    required this.title,
    required this.summary,
    required this.isExpanded,
    required this.onExpandedChanged,
    required this.child,
    this.isBusy = false,
    this.keepContentWhenCollapsed = false,
  });

  /// The content shown below the header while expanded.
  final Widget child;

  /// Whether [child] is being recomputed.
  final bool isBusy;

  /// Whether [child] is shown.
  final bool isExpanded;

  /// Whether [child] stays alive (hidden) while the panel is collapsed.
  final bool keepContentWhenCollapsed;

  /// Called with the new state when the header is tapped.
  final ValueChanged<bool> onExpandedChanged;

  /// One line about the content, such as its size or score.
  final String summary;

  /// The name of the stage.
  final String title;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(_panelBorderRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        // Expanded, the panel fills the height it is given; collapsed, it
        // shrinks to its header and leaves the room to the other panels.
        mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(colorScheme),
          // The same widgets whether expanded or not, so that a kept child
          // keeps its state when the panel is collapsed and expanded again.
          Flexible(
            flex: isExpanded ? 1 : 0,
            fit: FlexFit.tight,
            child: _buildBody(colorScheme),
          ),
        ],
      ),
    );
  }

  /// Builds the content area: [child] while expanded; while collapsed,
  /// nothing, or [child] kept alive offstage when [keepContentWhenCollapsed].
  Widget _buildBody(ColorScheme colorScheme) {
    if (!isExpanded && !keepContentWhenCollapsed) {
      return const SizedBox.shrink();
    }
    // Hidden content keeps its state but takes no room, no input, no focus.
    return Offstage(
      offstage: !isExpanded,
      child: ExcludeFocus(
        excluding: !isExpanded,
        child: TickerMode(
          enabled: isExpanded,
          child: SizedBox(
            // Offstage content is still laid out: give it a height to fill.
            height: isExpanded ? null : kScrollPanelHeight,
            // Use Material (not a colored Container) so descendant ListTiles
            // can paint their ink splashes and background on it.
            child: Material(
              color: colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(kPadding),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Builds the tappable header: title, summary, busy indicator and the
  /// expand/collapse chevron.
  Widget _buildHeader(ColorScheme colorScheme) {
    return InkWell(
      onTap: () => onExpandedChanged(!isExpanded),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kSpacingLarge,
          vertical: kSpacingSmall,
        ),
        child: Row(
          spacing: kSpacingLarge,
          children: [
            Text(title, style: const TextStyle(fontSize: kTitleFontSize)),
            Expanded(
              child: Text(
                summary,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colorScheme.onPrimaryContainer),
              ),
            ),
            if (isBusy) const CupertinoActivityIndicator(),
            Icon(isExpanded ? Icons.expand_less : Icons.expand_more),
          ],
        ),
      ),
    );
  }
}
