import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/core/background_ocr.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/settings.dart';
import 'package:textify_dashboard/panel1_source/panel1_source.dart';
import 'package:textify_dashboard/panel2_steps/panel2_steps.dart';
import 'package:textify_dashboard/panel3_results/panel3_results.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _edgeInsetsAllValue = 20.0;
const double _borderRadiusCircularRadius = 13;
const double _expansionPanelListMaterialGapSize = 10;
const int _homeScreenStateValue = 2;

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
  final Settings _settings = Settings();

  /// True while the source is producing a new image that it has not reported
  /// yet. Starts true because no source has reported its first image.
  bool _sourcePending = true;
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

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(_edgeInsetsAllValue),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
            child: ExpansionPanelList(
              expandedHeaderPadding: const EdgeInsets.all(0),
              materialGapSize: _expansionPanelListMaterialGapSize,
              expansionCallback: (int index, bool isExpanded) {
                setState(() {
                  switch (index) {
                    case 0:
                      _settings.isExpandedSource = isExpanded;
                    case 1:
                      _settings.isExpandedArtifactFound = isExpanded;
                    case _homeScreenStateValue:
                      _settings.isExpandedResults = isExpanded;
                  }
                });
                _settings.save();
              },
              children: [
                //
                // Panel 1 - Input Source
                //
                buildExpansionPanel(
                  context: context,
                  titleLeft: 'TEXTIFY',
                  titleCenter: sourceTitle(),
                  isExpanded: _settings.isExpandedSource,
                  // The results come from the source's image: keep producing
                  // it while the panel is collapsed.
                  keepContentWhenCollapsed: true,
                  content: PanelStep1Source(
                    transformationController: _transformationController,
                    onSourcePending: _onSourcePending,
                    onSourceChanged:
                        (
                          ui.Image? newImage,
                          List<String> expectedText,
                          String fontName,
                          bool _,
                        ) {
                          setState(() {
                            _sourcePending = false;
                            // Keep the user's zoom while editing the same
                            // picture (text, colors, font); reset it when
                            // the picture's size changes.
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
                ),

                //
                // Panel 2 - Steps
                //
                buildExpansionPanel(
                  context: context,
                  titleLeft: 'Steps',
                  titleCenter: _getDimensionOfImageSource(_imageSource),
                  isExpanded: _settings.isExpandedArtifactFound,
                  isBusy: _isProcessing,
                  content: PanelSteps(
                    textify: _textify,
                    isProcessing: _isProcessing,
                    imageSource: _imageSource,
                    regions: _textify.regionsFromDilated,
                    excludeLongLines: _config.excludeLongLines,
                    onExcludeLongLinesChanged: (bool value) {
                      _applyConfigAndRefresh(
                        _config.copyWith(excludeLongLines: value),
                      );
                    },
                    kernelSizeDilate: _config.dilationSize,
                    displayChoicesChanged: (int sizeDilate) {
                      _applyConfigAndRefresh(
                        _config.copyWith(dilationSize: max(1, sizeDilate)),
                      );
                    },
                    matchingThreshold: _config.matchingThreshold,
                    onMatchingThresholdChanged: (double value) {
                      _applyConfigAndRefresh(
                        _config.copyWith(matchingThreshold: value),
                      );
                    },
                    maxProcessingTimeMs: _config.maxProcessingTimeMs,
                    onMaxProcessingTimeChanged: (int value) {
                      _applyConfigAndRefresh(
                        _config.copyWith(maxProcessingTimeMs: value),
                      );
                    },
                    onReset: () {
                      // Reset
                      _applyConfigAndRefresh(
                        TextifyConfig.balanced.copyWith(
                          applyDictionaryCorrection: _settings.applyDictionary,
                        ),
                      );
                      centerViewers();
                    },
                    transformationController: _transformationController,
                  ),
                ),

                //
                // Panel 3 - Results / Text
                //
                buildExpansionPanel(
                  context: context,
                  titleLeft: 'Results',
                  titleCenter: _isProcessing
                      ? 'Processing...'
                      : getPercentageText(_textify.textFound),
                  isExpanded: _settings.isExpandedResults,
                  isBusy: _isProcessing,
                  content: PanelStep4Results(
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
                ),
              ],
            ),
          ),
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

  /// Returns the percentage of characters found in the text.
  ///
  /// This method calculates and formats the percentage of characters that were
  /// successfully identified in the processed text.
  ///
  /// Parameters:
  ///   - [textFoundSingleString]: The string containing the text found during processing.
  ///
  /// Returns:
  ///   A formatted string representing the percentage of characters found.
  String getPercentageText(String textFoundSingleString) {
    String percentage = '${textFoundSingleString.length} characters';

    if (_stringsExpectedToBeFoundInTheImage.isNotEmpty) {
      percentage += ' ';
      percentage += compareStringPercentage(
        _stringsExpectedToBeFoundInTheImage.join(),
        _textify.textFound.replaceAll('\n', ''),
      ).toStringAsFixed(0);
      percentage += '%';
    }
    return percentage;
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
