import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/labeled_checkbox.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _zoomFactor = 1.5;
const double _sliderWidth = 160;
const double _sliderValueWidth = 36;
const int _matchDivisions = 20;
const int _millisecondsPerSecond = 1000;
const double _groupLabelWidth = 70;

/// Toolbar for panel steps.
///
/// Two rows: how the steps are previewed (view, bounds, histogram, dilation,
/// zoom), then the OCR settings that change the result (match threshold, line
/// exclusion, timeout). Every control explains itself in a tooltip.
class Panel2Toolbar extends StatefulWidget {
  const Panel2Toolbar({
    super.key,
    required this.viewAsStep,
    required this.onViewChanged,
    required this.transformationController,
    //
    // region
    //
    required this.showRegions,
    required this.onShowRegionsChanged,
    //
    required this.excludeLongLines,
    required this.onExcludeLongLinesChanged,
    //
    // histogram
    //
    required this.showHistograms,
    required this.onShowHistogramsChanged,
    //
    // dilate
    //
    required this.kernelSizeDilate,
    required this.onDelateChanged,
    required this.matchingThreshold,
    required this.onMatchingThresholdChanged,
    required this.maxProcessingTimeMs,
    required this.onMaxProcessingTimeChanged,
    required this.onReset,
  });

  /// The largest dilation kernel size offered by the slider.
  static const int dilateMax = 60;

  /// The smallest dilation kernel size the OCR accepts.
  static const int dilateMin = 1;
  final bool excludeLongLines;
  final int kernelSizeDilate;
  final double matchingThreshold;
  final int maxProcessingTimeMs;
  final Function(int) onDelateChanged;
  final Function(bool) onExcludeLongLinesChanged;
  final Function(double) onMatchingThresholdChanged;
  final Function(int) onMaxProcessingTimeChanged;
  final Function onReset;
  final Function(bool) onShowHistogramsChanged;
  final Function(bool) onShowRegionsChanged;
  final Function(ViewAs) onViewChanged;
  final bool showHistograms;
  final bool showRegions;
  static const int timeoutMinMs = 1000;
  static const int timeoutStepMs = 1000;
  final TransformationController transformationController;
  final ViewAs viewAsStep;
  @override
  State<Panel2Toolbar> createState() => _Panel2ToolbarState();
}

class _Panel2ToolbarState extends State<Panel2Toolbar>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final Map<ViewAs, String> tabViews = {
    ViewAs.blackAndWhite: '1 B&W',
    ViewAs.region: '2 Dilated',
    ViewAs.artifacts: '3 Artifacts',
    ViewAs.characters: '4 Characters',
  };
  @override
  void initState() {
    super.initState();

    _tabController = TabController(
      initialIndex: widget.viewAsStep.index,
      length: tabViews.length,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacingSmall,
      children: [
        _buildGroup('Preview', [
          IntrinsicWidth(
            child: TabBar(
              isScrollable: true,
              controller: _tabController,
              tabs: tabViews.entries
                  .map((entry) => Tab(text: entry.value))
                  .toList(),
              onTap: (index) {
                // TabBar already animates the controller to the tapped index.
                widget.onViewChanged(tabViews.keys.elementAt(index));
              },
            ),
          ),
          LabeledCheckbox(
            label: 'Bounds',
            tooltip: 'Outline each text region found in the dilated image.',
            value: widget.showRegions,
            onChanged: (bool value) => widget.onShowRegionsChanged(value),
          ),
          LabeledCheckbox(
            label: 'Histogram',
            tooltip:
                'Show how much ink each column of a region holds: the gaps '
                'between characters are the columns without ink.',
            value: widget.showHistograms,
            onChanged: (bool value) => widget.onShowHistogramsChanged(value),
          ),
          _buildSlider(
            label: 'Dilate',
            tooltip:
                'How far the ink is grown to merge it into regions, shown in '
                'the Dilated view and as Bounds. Preview only: the OCR finds '
                'text lines by projection and does not use it.',
            value: widget.kernelSizeDilate.toDouble(),
            valueText: '${widget.kernelSizeDilate}',
            min: Panel2Toolbar.dilateMin.toDouble(),
            max: Panel2Toolbar.dilateMax.toDouble(),
            divisions: Panel2Toolbar.dilateMax - Panel2Toolbar.dilateMin,
            onChanged: (double value) => widget.onDelateChanged(value.round()),
          ),
          _buildZoomButtons(),
        ]),
        _buildGroup('OCR', [
          _buildSlider(
            label: 'Match',
            tooltip:
                'Minimum similarity for a shape to be read as a character. '
                'Higher rejects doubtful matches; lower accepts more guesses.',
            value: widget.matchingThreshold,
            valueText: widget.matchingThreshold.toStringAsFixed(
              kScoreFractionDigits,
            ),
            min: 0,
            max: 1,
            divisions: _matchDivisions,
            onChanged: (double value) =>
                widget.onMatchingThresholdChanged(value),
          ),
          LabeledCheckbox(
            label: 'Exclude lines',
            tooltip:
                'Ignore long horizontal and vertical lines, such as rules '
                'and borders, instead of reading them as characters.',
            value: widget.excludeLongLines,
            onChanged: (bool value) => widget.onExcludeLongLinesChanged(value),
          ),
          _buildTimeout(),
          Tooltip(
            message: 'Restore the default OCR and preview settings.',
            child: TextButton.icon(
              onPressed: () => widget.onReset(),
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset settings'),
            ),
          ),
        ]),
      ],
    );
  }

  /// Builds a row of [children] introduced by a short [title].
  Widget _buildGroup(String title, List<Widget> children) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: _groupLabelWidth,
          child: Text(
            title,
            style: TextStyle(
              fontSize: kCaptionFontSize,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: kSpacingLarge,
            runSpacing: kSpacingSmall,
            children: children,
          ),
        ),
      ],
    );
  }

  /// Builds a label whose dotted underline hints that [tooltip] explains it.
  Widget _buildLabel(String label, String tooltip) {
    return Tooltip(
      message: tooltip,
      child: Text(
        label,
        style: const TextStyle(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.dotted,
        ),
      ),
    );
  }

  /// Builds a labelled slider showing [valueText] beside it.
  Widget _buildSlider({
    required String label,
    required String tooltip,
    required double value,
    required String valueText,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildLabel(label, tooltip),
        SizedBox(
          width: _sliderWidth,
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            label: valueText,
            onChanged: onChanged,
          ),
        ),
        SizedBox(width: _sliderValueWidth, child: Text(valueText)),
      ],
    );
  }

  /// Builds the timeout value with buttons to shorten or lengthen it.
  Widget _buildTimeout() {
    final int shorter =
        widget.maxProcessingTimeMs - Panel2Toolbar.timeoutStepMs;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildLabel(
          'Timeout',
          'Stop processing an image after this long and return what was '
              'read so far.',
        ),
        IconButton(
          tooltip: 'Shorter',
          icon: const Icon(Icons.remove),
          // Disabled at the minimum rather than doing nothing.
          onPressed: shorter < Panel2Toolbar.timeoutMinMs
              ? null
              : () => widget.onMaxProcessingTimeChanged(shorter),
        ),
        Text('${widget.maxProcessingTimeMs ~/ _millisecondsPerSecond} s'),
        IconButton(
          tooltip: 'Longer',
          icon: const Icon(Icons.add),
          onPressed: () => widget.onMaxProcessingTimeChanged(
            widget.maxProcessingTimeMs + Panel2Toolbar.timeoutStepMs,
          ),
        ),
      ],
    );
  }

  /// Builds the zoom out, fit and zoom in buttons. The images also zoom with
  /// the mouse wheel or a pinch.
  Widget _buildZoomButtons() {
    final TransformationController controller = widget.transformationController;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Zoom out (or scroll)',
          icon: const Icon(Icons.zoom_out),
          onPressed: () {
            // Never smaller than fitting the view: that only adds margins.
            controller.value =
                controller.value.getMaxScaleOnAxis() / _zoomFactor <= 1
                ? Matrix4.identity()
                : controller.value * (1 / _zoomFactor);
          },
        ),
        IconButton(
          tooltip: 'Fit to view',
          icon: const Icon(Icons.fit_screen),
          onPressed: () => controller.value = Matrix4.identity(),
        ),
        IconButton(
          tooltip: 'Zoom in (or scroll)',
          icon: const Icon(Icons.zoom_in),
          onPressed: () => controller.value = controller.value * _zoomFactor,
        ),
      ],
    );
  }
}
