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
  String _fontName = '';
  ui.Image? _imageSource;
  final Settings _settings = Settings();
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
    _settings.load();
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
                  content: PanelStep1Source(
                    transformationController: _transformationController,
                    onSourceChanged:
                        (
                          ui.Image? newImage,
                          List<String> expectedText,
                          String fontName,
                          bool _,
                        ) {
                          setState(() {
                            _imageSource = newImage;
                            centerViewers();
                            _stringsExpectedToBeFoundInTheImage = expectedText
                                .where((str) => str.isNotEmpty)
                                .toList(); // remove empty entries
                            _fontName = fontName;
                          });

                          _debouceStartConvertImageToText();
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
                  content: PanelSteps(
                    textify: _textify,
                    imageSource: _imageSource,
                    regions: _textify.regionsFromDilated,
                    excludeLongLines: _textify.config.excludeLongLines,
                    onExcludeLongLinesChanged: (bool value) {
                      _applyConfigAndRefresh(
                        _config.copyWith(excludeLongLines: value),
                      );
                    },
                    kernelSizeDilate: _textify.config.dilationSize,
                    displayChoicesChanged: (int sizeDilate) {
                      _applyConfigAndRefresh(
                        _config.copyWith(dilationSize: max(1, sizeDilate)),
                      );
                    },
                    matchingThreshold: _textify.config.matchingThreshold,
                    onMatchingThresholdChanged: (double value) {
                      _applyConfigAndRefresh(
                        _config.copyWith(matchingThreshold: value),
                      );
                    },
                    maxProcessingTimeMs: _textify.config.maxProcessingTimeMs,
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
                  titleCenter: getPercentageText(_textify.textFound),
                  isExpanded: _settings.isExpandedResults,
                  content: PanelStep4Results(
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

  void _applyConfigAndRefresh(TextifyConfig config) {
    setState(() {
      _config = config;
      _resetTextify();
      _debouceStartConvertImageToText();
    });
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
      });
    }
  }

  /// Debounces the start of image to text conversion.
  ///
  /// This method delays the OCR processing to avoid excessive calls when
  /// the user is rapidly changing inputs.
  void _debouceStartConvertImageToText() {
    if (_imageSource == null) {
      _clearState();
      return;
    }

    debouncer.run(() async {
      final result = await processImageWithBackgroundIsolate(
        image: _imageSource!,
        config: _config,
        characterDefinitionsJson: Textify.characterDefinitions.toJsonString(),
      );
      if (mounted) {
        setState(() {
          _textify = result;
        });
      }
    });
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
    // Load the raw JSON on the main isolate (async I/O, non-blocking)
    final String jsonString = await rootBundle.loadString(
      'packages/textify/assets/matrices.json',
    );

    // Parse on the main isolate — CharacterDefinitions is a static singleton
    // that must be populated here. The cache avoids re-serializing later.
    Textify.characterDefinitions.fromJsonString(jsonString);

    if (mounted) {
      _debouceStartConvertImageToText();
    }
  }

  /// Replaces the OCR results with an empty [Textify] using the current config.
  void _resetTextify() {
    _textify = Textify(config: _config);
  }
}
