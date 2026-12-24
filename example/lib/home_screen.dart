import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/background_ocr.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/settings.dart';
import 'package:textify_dashboard/panel1_source/panel1_source.dart';
import 'package:textify_dashboard/panel2_steps/panel2_steps.dart';
import 'package:textify_dashboard/panel3_results/panel3_results.dart';
import 'package:textify_dashboard/widgets/dashboard_panel.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _edgeInsetsAllValue = 20.0;

/// Shares of the window height of the top panels and of the steps panel when
/// both are expanded: the source needs room for its inputs and its image.
const int _topPanelsFlex = 3;
const int _stepsPanelFlex = 2;

///
class HomeScreen extends StatefulWidget {
  ///
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late TextifyConfig _config;
  bool _definitionsLoaded = false;
  String _fontName = '';
  ui.Image? _imageSource;

  /// True from the moment an input changes until its OCR result is shown.
  /// Starts true because the character definitions are still loading.
  bool _isProcessing = true;

  /// Incremented for every OCR request; results of older requests are dropped.
  int _ocrRunId = 0;

  /// Keep each panel's state when the layout moves it (wide vs narrow).
  final GlobalKey _resultsPanelKey = GlobalKey();
  final Settings _settings = Settings();
  final GlobalKey _sourcePanelKey = GlobalKey();

  /// True while the source is producing a new image that it has not reported
  /// yet. Starts true because no source has reported its first image.
  bool _sourcePending = true;
  final GlobalKey _stepsPanelKey = GlobalKey();
  List<String> _stringsExpectedToBeFoundInTheImage = [];
  late Textify _textify;
  final TransformationController _transformationController =
      TransformationController();
  Debouncer debouncer = Debouncer(kDebounceDuration);
  ViewAs viewAs = ViewAs.characters;
  @override
  void initState() {
    super.initState();

    _config = const TextifyConfig();
    _resetTextify();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initInBackground();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    // No app bar: the window title already names the app.
    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, BoxConstraints constraints) {
            final Widget source = _buildSourcePanel();
            final Widget results = _buildResultsPanel();
            final Widget steps = _buildStepsPanel();
            final bool isWide = constraints.maxWidth >= kWideLayoutMinWidth;
            if (isWide && constraints.maxHeight >= kFillLayoutMinHeight) {
              return _buildFillLayout(source, results, steps);
            }
            return _buildScrollLayout(source, results, steps, isWide: isWide);
          },
        ),
      ),
    );
  }

  /// Centers viewers in the UI.
  ///
  /// This method calculates and sets the center position for image viewers
  /// based on the available screen space.
  void centerViewers() {
    _transformationController.value = Matrix4.identity();
  }

  /// Returns the one-line summary of the results: how many characters were
  /// found and, when the expected text is known, how closely they match it.
  String getPercentageText(String textFoundSingleString) {
    String summary = '${textFoundSingleString.length} characters';

    if (_stringsExpectedToBeFoundInTheImage.isNotEmpty) {
      final String percentage = compareStringPercentage(
        _stringsExpectedToBeFoundInTheImage.join(),
        _textify.textFound.replaceAll('\n', ''),
      ).toStringAsFixed(0);
      summary += ' · $percentage% match';
    }
    return summary;
  }

  /// Applies [config] and reprocesses the current image with it.
  ///
  /// The previous result stays on screen, marked as processing, until the
  /// new one is ready.
  void _applyConfigAndRefresh(TextifyConfig config) {
    // Rebuild now so the controls show the new values right away.
    setState(() {
      _config = config;
    });
    _scheduleOcr();
  }

  /// Lays the panels out to fill the window: the source and the results side
  /// by side on top, so that a change and its effect are on screen together,
  /// and the steps below. A collapsed panel shrinks to its header and leaves
  /// its room to the expanded ones, in height and, on top, in width.
  Widget _buildFillLayout(Widget source, Widget results, Widget steps) {
    final bool isSourceOpen = _settings.isExpandedSource;
    final bool isResultsOpen = _settings.isExpandedResults;
    Widget sideBySide() => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacingLarge,
      children: [
        Expanded(child: source),
        Expanded(child: results),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(_edgeInsetsAllValue),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: kSpacingLarge,
        children: [
          if (isSourceOpen && isResultsOpen)
            Expanded(flex: _topPanelsFlex, child: sideBySide())
          else if (isSourceOpen || isResultsOpen) ...[
            // The collapsed one is a header row; the open one takes the
            // full width below or above it.
            if (isSourceOpen)
              Expanded(flex: _topPanelsFlex, child: source)
            else
              source,
            if (isResultsOpen)
              Expanded(flex: _topPanelsFlex, child: results)
            else
              results,
          ] else
            sideBySide(),
          if (_settings.isExpandedArtifactFound)
            Expanded(flex: _stepsPanelFlex, child: steps)
          else
            steps,
        ],
      ),
    );
  }

  /// Builds the panel showing the recognized text.
  Widget _buildResultsPanel() {
    return DashboardPanel(
      key: _resultsPanelKey,
      title: 'Results',
      summary: _isProcessing
          ? 'Processing...'
          : _imageSource == null
          ? 'No image'
          : getPercentageText(_textify.textFound),
      isExpanded: _settings.isExpandedResults,
      onExpandedChanged: (bool value) {
        setState(() => _settings.isExpandedResults = value);
        _settings.save();
      },
      isBusy: _isProcessing,
      child: PanelStep4Results(
        isProcessing: _isProcessing,
        font: _fontName,
        expectedStrings: _stringsExpectedToBeFoundInTheImage,
        textify: _textify,
        settings: _settings,
        onSettingsChanged: () {
          _applyConfigAndRefresh(
            _config.copyWith(
              applyDictionaryCorrection: _settings.applyDictionary,
            ),
          );
        },
      ),
    );
  }

  /// Lays the panels out in a scrolling page, each expanded one
  /// [kScrollPanelHeight] tall: used when the window is too narrow or too
  /// short for the panels to share its height. [isWide] puts the source and
  /// the results side by side.
  Widget _buildScrollLayout(
    Widget source,
    Widget results,
    Widget steps, {
    required bool isWide,
  }) {
    Widget sized(Widget panel, bool isExpanded) =>
        isExpanded ? SizedBox(height: kScrollPanelHeight, child: panel) : panel;
    final Widget sizedSource = sized(source, _settings.isExpandedSource);
    final Widget sizedResults = sized(results, _settings.isExpandedResults);
    final Widget sizedSteps = sized(steps, _settings.isExpandedArtifactFound);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(_edgeInsetsAllValue),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: kSpacingLarge,
        children: isWide
            ? [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: kSpacingLarge,
                  children: [
                    Expanded(child: sizedSource),
                    Expanded(child: sizedResults),
                  ],
                ),
                sizedSteps,
              ]
            : [sizedSource, sizedResults, sizedSteps],
      ),
    );
  }

  /// Builds the panel choosing and showing the source image.
  Widget _buildSourcePanel() {
    final String dimensions = _getDimensionOfImageSource(_imageSource);
    return DashboardPanel(
      key: _sourcePanelKey,
      title: 'Source',
      summary: dimensions.isEmpty
          ? sourceTabName()
          : '${sourceTabName()} · $dimensions',
      isExpanded: _settings.isExpandedSource,
      onExpandedChanged: (bool value) {
        setState(() => _settings.isExpandedSource = value);
        _settings.save();
      },
      // The results come from the source's image: keep producing it while
      // the panel is collapsed.
      keepContentWhenCollapsed: true,
      child: PanelStep1Source(
        transformationController: _transformationController,
        onSourcePending: _onSourcePending,
        onTabChanged: () => setState(() {}),
        onSourceChanged:
            (
              ui.Image? newImage,
              List<String> expectedText,
              String fontName,
              bool _,
            ) {
              setState(() {
                _sourcePending = false;
                // Keep the user's zoom while editing the same picture
                // (text, colors, font); reset it when its size changes.
                if (newImage?.width != _imageSource?.width ||
                    newImage?.height != _imageSource?.height) {
                  centerViewers();
                }
                _imageSource = newImage;
                _stringsExpectedToBeFoundInTheImage = expectedText
                    .where((str) => str.isNotEmpty)
                    .toList(); // remove empty entries
                _fontName = fontName;
              });

              // The sources debounce their own input already.
              _scheduleOcr(debounce: false);
            },
      ),
    );
  }

  /// Builds the panel showing the intermediate OCR steps.
  Widget _buildStepsPanel() {
    return DashboardPanel(
      key: _stepsPanelKey,
      title: 'Steps',
      summary: _isProcessing
          ? 'Processing...'
          : _imageSource == null
          ? 'No image'
          : '${_textify.bands.totalArtifacts} artifacts · '
                '${NumberFormat.decimalPattern().format(_textify.duration)} ms',
      isExpanded: _settings.isExpandedArtifactFound,
      onExpandedChanged: (bool value) {
        setState(() => _settings.isExpandedArtifactFound = value);
        _settings.save();
      },
      isBusy: _isProcessing,
      child: PanelSteps(
        textify: _textify,
        isProcessing: _isProcessing,
        imageSource: _imageSource,
        regions: _textify.regionsFromDilated,
        excludeLongLines: _config.excludeLongLines,
        onExcludeLongLinesChanged: (bool value) {
          _applyConfigAndRefresh(_config.copyWith(excludeLongLines: value));
        },
        kernelSizeDilate: _config.dilationSize,
        displayChoicesChanged: (int sizeDilate) {
          // The OCR finds lines by projection and does not use the dilation:
          // only the Steps preview needs updating, which it does by itself.
          setState(() {
            _config = _config.copyWith(dilationSize: max(1, sizeDilate));
          });
        },
        matchingThreshold: _config.matchingThreshold,
        onMatchingThresholdChanged: (double value) {
          _applyConfigAndRefresh(_config.copyWith(matchingThreshold: value));
        },
        maxProcessingTimeMs: _config.maxProcessingTimeMs,
        onMaxProcessingTimeChanged: (int value) {
          _applyConfigAndRefresh(_config.copyWith(maxProcessingTimeMs: value));
        },
        onReset: () {
          _applyConfigAndRefresh(
            TextifyConfig.balanced.copyWith(
              applyDictionaryCorrection: _settings.applyDictionary,
            ),
          );
        },
        transformationController: _transformationController,
      ),
    );
  }

  /// Clears the current state.
  ///
  /// This method resets the application state, clearing any previous OCR results
  /// and preparing for a new image processing session.
  void _clearState() {
    if (mounted) {
      setState(() {
        _config = _config.copyWith(
          applyDictionaryCorrection: _settings.applyDictionary,
        );
        _resetTextify();
        _isProcessing = false;
      });
    }
  }

  String _getDimensionOfImageSource(ui.Image? imageSource) {
    if (imageSource == null) {
      return '';
    }
    return '${imageSource.width} x ${imageSource.height}';
  }

  /// Initializes the application in the background.
  ///
  /// This method loads character definitions from JSON and prepares the OCR system
  /// for processing images. It's called during app initialization to load required data.
  Future<void> _initInBackground() async {
    // Restore the saved settings before the first OCR run, so that it uses
    // the saved dictionary choice and the panels open as they were left.
    await _settings.load();
    if (mounted) {
      setState(() {
        _config = _config.copyWith(
          applyDictionaryCorrection: _settings.applyDictionary,
        );
      });
    }

    // Load the raw JSON on the main isolate (async I/O, non-blocking)
    final String jsonString = await rootBundle.loadString(
      'packages/textify/assets/matrices.json',
    );

    // Parse on the main isolate — CharacterDefinitions is a static singleton
    // that must be populated here. The cache avoids re-serializing later.
    Textify.characterDefinitions.fromJsonString(jsonString);
    _definitionsLoaded = true;

    if (mounted) {
      _scheduleOcr(debounce: false);
    }
  }

  /// Marks the results as out of date as soon as an input starts changing,
  /// before the (debounced) new input arrives.
  void _markPending() {
    if (mounted && !_isProcessing) {
      setState(() {
        _isProcessing = true;
      });
    }
  }

  /// Called when the source starts producing a new image.
  void _onSourcePending() {
    _sourcePending = true;
    _markPending();
  }

  /// Replaces the OCR results with an empty [Textify] using the current config.
  void _resetTextify() {
    _textify = Textify(config: _config);
  }

  /// Runs the OCR request [runId] in a background isolate and shows its
  /// result, unless a newer request was made in the meantime.
  Future<void> _runOcr(int runId) async {
    final ui.Image? image = _imageSource;
    if (image == null || runId != _ocrRunId) {
      return;
    }

    Textify? result;
    try {
      result = await processImageWithBackgroundIsolate(
        image: image,
        config: _config,
        characterDefinitionsJson: Textify.characterDefinitions.toJsonString(),
      );
    } catch (error) {
      if (mounted && runId == _ocrRunId) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('OCR failed: $error')));
      }
    }

    if (!mounted || runId != _ocrRunId) {
      // A newer request is running; its result will be shown instead.
      return;
    }
    setState(() {
      if (result == null) {
        // Never show the previous image's result as if it were this one's.
        _resetTextify();
      } else {
        _textify = result;
      }
      _isProcessing = false;
    });
  }

  /// Runs OCR on the current image with the current config.
  ///
  /// The results are marked as processing immediately. With [debounce], the
  /// run waits until the input stops changing, to avoid excessive calls while
  /// the user drags a slider. Only the result of the latest request is shown.
  void _scheduleOcr({bool debounce = true}) {
    final int runId = ++_ocrRunId;
    debouncer.cancel();

    if (!_definitionsLoaded) {
      // _initInBackground schedules a run once the definitions are loaded.
      _markPending();
      return;
    }

    if (_imageSource == null) {
      if (_sourcePending) {
        // The source is still producing its image; it reports it when ready.
        _markPending();
      } else {
        _clearState();
      }
      return;
    }

    _markPending();

    if (debounce) {
      debouncer.run(() => _runOcr(runId));
    } else {
      _runOcr(runId);
    }
  }
}
