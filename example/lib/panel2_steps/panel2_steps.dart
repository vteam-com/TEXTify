import 'dart:math';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/image_helpers.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/background_ocr.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/generate_image.dart';
import 'package:textify_dashboard/panel2_steps/display_bands_and_artifacts.dart';
import 'package:textify_dashboard/panel2_steps/panel2_steps_toolbar.dart';
import 'package:textify_dashboard/widgets/busy_overlay.dart';
import 'package:textify_dashboard/widgets/custom_interactive_viewer.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/panel1_content.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const int _withAlphaA = 200;
const double _strokeWidthValue = 2.0;
const int _iFactor = 2;
const int _yValue = 2;

/// Panel steps widget.
///
/// Displays the OCR processing steps and results in a structured way.
class PanelSteps extends StatefulWidget {
  const PanelSteps({
    super.key,
    required this.textify,
    required this.isProcessing,
    required this.imageSource,
    required this.regions,
    required this.excludeLongLines,
    required this.onExcludeLongLinesChanged,
    required this.kernelSizeDilate,
    required this.displayChoicesChanged,
    required this.matchingThreshold,
    required this.onMatchingThresholdChanged,
    required this.maxProcessingTimeMs,
    required this.onMaxProcessingTimeChanged,
    required this.onReset,
    required this.transformationController,
  });
  final Function(int) displayChoicesChanged;
  final bool excludeLongLines;
  final ui.Image? imageSource;

  /// Whether the OCR result in [textify] is out of date and being recomputed.
  final bool isProcessing;
  final int kernelSizeDilate;
  final double matchingThreshold;
  final int maxProcessingTimeMs;
  final Function(bool) onExcludeLongLinesChanged;
  final Function(double) onMatchingThresholdChanged;
  final Function(int) onMaxProcessingTimeChanged;
  final Function onReset;
  final List<IntRect> regions;
  final Textify textify;
  final TransformationController transformationController;
  @override
  State<PanelSteps> createState() => _PanelStepsState();
}

class _PanelStepsState extends State<PanelSteps> {
  ui.Image? _imageBW;
  ui.Image? _imageDilated;

  /// Error of the last [updateImages] run, shown instead of the images.
  String? _imageError;
  bool _isReady = false;

  /// The B&W or dilated image with the bounds and histograms drawn over it,
  /// cached so that it is only drawn again when one of [_overlayInputs]
  /// changes, not on every rebuild.
  ui.Image? _overlay;

  /// The inputs [_overlay] was drawn from.
  Object? _overlayInputs;
  List<IntRect> _regions = [];
  List<List<int>> _regionsHistograms = [];
  bool _showHistograms = false;
  bool _showRegions = false;

  /// Incremented for every [updateImages] request; older results are dropped.
  int _updateRunId = 0;
  late ViewAs _viewAs;
  Debouncer debouncer = Debouncer(kDebounceDuration);
  ui.Image? imageToDisplay;
  @override
  void initState() {
    super.initState();
    _viewAs = ViewAs.blackAndWhite;
    // The panel is rebuilt from scratch when it is expanded again.
    updateImages(debounce: false);
  }

  @override
  void dispose() {
    debouncer.cancel();
    _overlay?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PanelSteps oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool imageChanged = oldWidget.imageSource != widget.imageSource;
    if (imageChanged || oldWidget.kernelSizeDilate != widget.kernelSizeDilate) {
      setState(() {
        _isReady = false;
        _imageError = null;
      });
      // A new image comes already debounced by its source: process it right
      // away. Only repeated clicks on the dilate buttons need debouncing.
      updateImages(debounce: !imageChanged);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PanelStepContent(
      top: Panel2Toolbar(
        viewAsStep: _viewAs,
        transformationController: widget.transformationController,
        onViewChanged: (ViewAs view) {
          setState(() {
            _viewAs = view;
          });
        },

        //
        // Region
        //
        showRegions: _showRegions,
        onShowRegionsChanged: (value) {
          setState(() {
            _showRegions = value;
          });
        },

        //
        excludeLongLines: widget.excludeLongLines,
        onExcludeLongLinesChanged: widget.onExcludeLongLinesChanged,

        //
        // Histogram
        //
        showHistograms: _showHistograms,
        onShowHistogramsChanged: (value) {
          setState(() {
            _showHistograms = value;
          });
        },

        //
        // Dilate
        //
        kernelSizeDilate: widget.kernelSizeDilate,
        onDelateChanged: widget.displayChoicesChanged,
        matchingThreshold: widget.matchingThreshold,
        onMatchingThresholdChanged: widget.onMatchingThresholdChanged,
        maxProcessingTimeMs: widget.maxProcessingTimeMs,
        onMaxProcessingTimeChanged: widget.onMaxProcessingTimeChanged,

        onReset: widget.onReset,
      ),
      center: centerContent(),
      // The artifact views open the details of a tapped artifact.
      bottom: switch (_viewAs) {
        ViewAs.artifacts || ViewAs.characters => Text(
          'Tap an artifact to see how it was matched.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: kCaptionFontSize,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        ViewAs.blackAndWhite || ViewAs.region => null,
      },
    );
  }

  /// Builds the centered content widget based on the current view state.
  ///
  /// Returns a widget that displays the image with appropriate overlays
  /// depending on the current view mode (black and white, region, artifacts, or characters).
  Widget centerContent() {
    if (widget.imageSource == null) {
      return Center(child: Text('No input image'));
    }

    if (_imageError != null) {
      return Center(child: Text(_imageError!));
    }

    if (_imageBW == null || _imageDilated == null) {
      // Nothing computed yet: there is no previous result to show.
      return Center(
        child: CupertinoActivityIndicator(radius: kActivityIndicatorRadius),
      );
    }

    // The B&W and region views depend on this panel's own processing; the
    // artifact and character views depend on the OCR result.
    final bool isBusy = switch (_viewAs) {
      ViewAs.blackAndWhite || ViewAs.region => !_isReady,
      ViewAs.artifacts || ViewAs.characters => widget.isProcessing,
    };

    return BusyOverlay(isBusy: isBusy, child: _buildView());
  }

  /// Draws rectangles and histograms on an image based on detected regions.
  ///
  /// This method takes an input image and draws rectangles around detected regions,
  /// optionally including histogram information for each region.
  ///
  /// [image] The input ui.Image to draw rectangles on
  /// Returns a new ui.Image with rectangles and histograms drawn on it
  ui.Image drawRectanglesOnImage(ui.Image image) {
    // Draw rectangles found in regions over the image
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Draw the original image first
    canvas.drawImage(image, Offset.zero, Paint());

    // Draw rectangles over the image
    final paintRed = Paint()
      ..color = Colors.red.withAlpha(_withAlphaA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidthValue;

    final paintGreen = Paint()
      ..color = Colors.green.withAlpha(_withAlphaA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidthValue;

    for (int i = 0; i < _regions.length; i++) {
      final IntRect region = _regions[i];
      if (_showRegions) {
        canvas.drawRect(
          intRectToRectDouble(region),
          (i % _iFactor) == 0 ? paintRed : paintGreen,
        );
      }

      // Paint the histogram in the rect space
      if (_showHistograms) {
        final histogramForThisRect = _regionsHistograms[i];
        if (histogramForThisRect.isNotEmpty) {
          final histogramPaint = Paint()
            ..color = Colors.blue.withAlpha(_withAlphaA)
            ..style = PaintingStyle.fill;

          final double barWidth = region.width / histogramForThisRect.length;
          final double maxValue = histogramForThisRect.reduce(max).toDouble();

          for (int j = 0; j < histogramForThisRect.length; j++) {
            if (maxValue > 0) {
              final int barHeight = histogramForThisRect[j];

              final double x = region.left + (j * barWidth);
              final double top = region.bottom - (barHeight * 2);
              for (double y = top; y < region.bottom; y += _yValue) {
                canvas.drawRect(
                  Rect.fromLTWH(x, y, barWidth, 1),
                  histogramPaint,
                );
              }
            }
          }
        }
      }
    }

    // Convert to an image
    final ui.Picture picture = recorder.endRecording();
    return picture.toImageSync(image.width, image.height);
  }

  /// Updates the images by processing the input image through various OCR steps.
  ///
  /// This method handles the complete image processing pipeline including:
  /// 1. Converting to black and white (lightweight task)
  /// 2. Heavy processing on background isolate for dilation, region detection, etc.
  /// 3. Converting results back to images for display
  ///
  /// With [debounce], it waits until the input stops changing. Only the
  /// result of the latest request is shown.
  void updateImages({bool debounce = true}) {
    final int runId = ++_updateRunId;
    debouncer.cancel();
    if (debounce) {
      debouncer.run(() => _processImages(runId));
    } else {
      _processImages(runId);
    }
  }

  /// Builds a widget for displaying artifacts with interactive viewer.
  ///
  /// This method creates a [CustomInteractiveViewer] that allows users to
  /// zoom and pan the artifact display. It wraps the [DisplayBandsAndArtifacts]
  /// widget with transformation capabilities.
  ///
  /// Parameters:
  ///   - `transformationController`: The controller managing the transformation
  ///     state for the viewer.
  ///
  /// Returns:
  ///   A widget that displays artifacts within an interactive viewer.
  Widget widgetForDisplayingArtifacts(
    TransformationController transformationController,
  ) {
    return CustomInteractiveViewer(
      transformationController: transformationController,
      child: DisplayBandsAndArtifacts(
        textify: widget.textify,
        viewAs: _viewAs,
        showRegions: _showRegions,
        showHistogram: _showHistograms,
      ),
    );
  }

  /// Builds the image or artifacts view selected by [_viewAs].
  Widget _buildView() {
    switch (_viewAs) {
      case ViewAs.blackAndWhite:
        imageToDisplay = _imageBW;
        return buildInteractiveImageViewer(
          _overlayOf(imageToDisplay!),
          widget.transformationController,
        );

      case ViewAs.region:
        imageToDisplay = _imageDilated;
        return buildInteractiveImageViewer(
          _overlayOf(imageToDisplay!),
          widget.transformationController,
        );

      case ViewAs.artifacts:
      case ViewAs.characters:
        return widgetForDisplayingArtifacts(widget.transformationController);
    }
  }

  /// Returns [base] with the bounds and histograms drawn over it, drawing it
  /// again only when [base], the regions or the display options changed.
  ui.Image _overlayOf(ui.Image base) {
    final Object inputs = (
      base,
      _regions,
      _regionsHistograms,
      _showRegions,
      _showHistograms,
    );
    if (_overlay == null || inputs != _overlayInputs) {
      _overlay?.dispose();
      _overlay = drawRectanglesOnImage(base);
      _overlayInputs = inputs;
    }
    return _overlay!;
  }

  /// Runs the [updateImages] request [runId] and shows its result, unless a
  /// newer request was made in the meantime.
  Future<void> _processImages(int runId) async {
    if (widget.imageSource == null) {
      if (mounted) {
        setState(() {
          _isReady = true;
          _imageError = null;
          _regions = [];
          _regionsHistograms = [];
          _imageBW = null;
          _imageDilated = null;
        });
      }
      return;
    }

    try {
      //
      // Task 1 - Convert to B&W (lightweight, OK on main isolate)
      //
      final ui.Image imageBW = await imageToBlackOnWhite(widget.imageSource!);

      //
      // Task 2-5 - Heavy processing on background isolate
      //
      final StepProcessingResult result =
          await processImageForStepsWithBackgroundIsolate(
            image: imageBW,
            kernelSize: widget.kernelSizeDilate,
          );

      //
      // Convert dilated matrix back to image for display
      //
      final imageDilated = await imageFromMatrix(result.dilatedImage);

      if (!mounted || runId != _updateRunId) {
        // The input changed while processing; a newer request will finish.
        return;
      }
      setState(() {
        _regions = result.regions;
        _regionsHistograms = result.regionHistograms;
        _imageBW = imageBW;
        _imageDilated = imageDilated;
        _imageError = null;
        _isReady = true;
      });
    } catch (error) {
      if (!mounted || runId != _updateRunId) {
        return;
      }
      // Never show the previous image's steps as if they were this one's.
      setState(() {
        _regions = [];
        _regionsHistograms = [];
        _imageBW = null;
        _imageDilated = null;
        _imageError = 'Processing failed: $error';
        _isReady = true;
      });
    }
  }
}
