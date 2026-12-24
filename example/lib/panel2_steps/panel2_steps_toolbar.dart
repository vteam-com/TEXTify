import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _wrapRunSpacing = 20;
const double _panel2ToolbarStateValue = 1.5;
const double _valueFactor = 1.5;
const double _panel2ToolbarStateRowSpacing = 20;
const double _sizedBoxWidth = 160;
const int _sliderDivisions = 20;

/// Toolbar for panel steps.
///
/// Provides controls and options for configuring OCR processing steps.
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
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: kSpacingLarge,
      runSpacing: _wrapRunSpacing,
      children: [
        // TabsView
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
        IntrinsicWidth(
          child: Row(
            spacing: kSpacingSmall,
            children: [
              OutlinedButton(
                onPressed: () {
                  widget.transformationController.value =
                      widget.transformationController.value *
                      (1 / _panel2ToolbarStateValue);
                },
                child: const Text('-'),
              ),
              Text('Zoom'),
              OutlinedButton(
                onPressed: () {
                  widget.transformationController.value =
                      widget.transformationController.value * _valueFactor;
                },
                child: const Text('+'),
              ),
            ],
          ),
        ),

        IntrinsicWidth(child: _buildDilateButtons()),

        IntrinsicWidth(
          child: Row(
            spacing: _panel2ToolbarStateRowSpacing,
            children: [
              Row(
                children: [
                  const Text('Bounds'),
                  Checkbox(
                    value: widget.showRegions,
                    onChanged: (value) => widget.onShowRegionsChanged(value!),
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Histogram'),
                  Checkbox(
                    value: widget.showHistograms,
                    onChanged: (value) =>
                        widget.onShowHistogramsChanged(value!),
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Exclude Lines'),
                  Checkbox(
                    value: widget.excludeLongLines,
                    onChanged: (value) =>
                        widget.onExcludeLongLinesChanged(value!),
                  ),
                ],
              ),
            ],
          ),
        ),
        IntrinsicWidth(
          child: Row(
            spacing: kSpacingSmall,
            children: [
              const Text('Match'),
              SizedBox(
                width: _sizedBoxWidth,
                child: Slider(
                  min: 0.0,
                  max: 1.0,
                  divisions: _sliderDivisions,
                  value: widget.matchingThreshold,
                  onChanged: widget.onMatchingThresholdChanged,
                ),
              ),
              Text(
                widget.matchingThreshold.toStringAsFixed(kScoreFractionDigits),
              ),
            ],
          ),
        ),
        IntrinsicWidth(
          child: Row(
            spacing: kSpacingSmall,
            children: [
              _buildButton(
                '-',
                // Disabled at the minimum rather than doing nothing.
                widget.maxProcessingTimeMs - Panel2Toolbar.timeoutStepMs <
                        Panel2Toolbar.timeoutMinMs
                    ? null
                    : () => widget.onMaxProcessingTimeChanged(
                        widget.maxProcessingTimeMs -
                            Panel2Toolbar.timeoutStepMs,
                      ),
              ),
              Text(
                'Timeout\n${widget.maxProcessingTimeMs}ms',
                textAlign: TextAlign.center,
              ),
              _buildButton('+', () {
                widget.onMaxProcessingTimeChanged(
                  widget.maxProcessingTimeMs + Panel2Toolbar.timeoutStepMs,
                );
              }),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () {
            widget.onReset();
          },
          child: Text('Reset'),
        ),
      ],
    );
  }

  /// Builds a small text button, disabled when [onPressed] is null.
  Widget _buildButton(String label, VoidCallback? onPressed) {
    return OutlinedButton(onPressed: onPressed, child: Text(label));
  }

  /// Builds the dilate buttons.
  ///
  /// This method creates the UI elements for the dilate buttons used in the toolbar.
  ///
  /// @return A widget containing the dilate buttons
  Widget _buildDilateButtons() {
    return Row(
      spacing: kSpacingSmall,
      children: [
        _buildButton(
          '-',
          // Disabled at the minimum: a smaller size would be clamped back to
          // it and only reprocess the image for nothing.
          widget.kernelSizeDilate <= Panel2Toolbar.dilateMin
              ? null
              : () => widget.onDelateChanged(widget.kernelSizeDilate - 1),
        ),
        Text('Dilate\n${widget.kernelSizeDilate}', textAlign: TextAlign.center),
        _buildButton('+', () {
          widget.onDelateChanged(widget.kernelSizeDilate + 1);
        }),
      ],
    );
  }
}
