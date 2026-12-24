import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:textify/models/textify_config.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/generate_image.dart';
import 'package:textify_dashboard/core/image_generator_input.dart';
import 'package:textify_dashboard/core/preferences.dart';
import 'package:textify_dashboard/generate_samples/generate_unit_test_sample_images.dart';
import 'package:textify_dashboard/panel1_source/update_character_definitions.dart';
import 'package:textify_dashboard/widgets/busy_overlay.dart';
import 'package:textify_dashboard/widgets/color_swatch_picker.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/panel1_content.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const int _imageSourceGeneratedStateDurationMilliseconds = 400;
const double _edgeInsetsSymmetricVertical = 20.0;
const double _sizedBoxWidth = 80;
const double _textStyleFontSize = 16;
const double _sliderMin = 10;
const double _sliderMax = 100;
const double _buildPickFontSizedBoxWidth = 100;
const double _pickColorRowSpacing = 5;
const double _containerHeight = 20;
const double _edgeInsetsSymmetricHorizontal = 5;
const int _toRadixStringRadix = 16;
const int _substringStart = 2;
const double _luminanceLimit = 0.5;
const double _buildActionButtonsRowSpacing = 10;

/// This widget is responsible for displaying and managing the settings of the application.
/// It includes controls for font size and font selection, as well as a preview of the text.
/// The widget adapts its layout based on the screen size, displaying the controls and preview
/// side by side on larger screens and stacked on smaller screens.
///
/// The [onImageChanged] callback is triggered when the font size is changed, and the
/// [onSelectedFontChanged] callback is triggered when a new font is selected.
///
/// This widget is designed to be flexible and easy to use, making it simple to integrate
/// into any Flutter application that requires user-adjustable text settings.
class ImageSourceGenerated extends StatefulWidget {
  const ImageSourceGenerated({
    super.key,
    required this.transformationController,
    required this.onImagePending,
    required this.onImageChanged,
  });

  final Function(
    ui.Image? image,
    List<String> expectedCharacters,
    String fontName,
    bool includeSpaceDetections,
  )
  onImageChanged;

  /// Called as soon as an input changes, before the new image is generated.
  final VoidCallback onImagePending;

  final TransformationController transformationController;

  @override
  State<ImageSourceGenerated> createState() => _ImageSourceGeneratedState();
}

class _ImageSourceGeneratedState extends State<ImageSourceGenerated> {
  /// Incremented for every generation request; older images are dropped.
  int _generateRunId = 0;
  ui.Image? _imageGenerated;

  /// True from an input change until the matching image is generated.
  bool _isGenerating = true;
  final List<TextEditingController> _textControllers = List.generate(
    ImageGeneratorInput.defaultTextLines.length,
    (_) => TextEditingController(),
  );
  List<String> availableFonts = [
    'Arial',
    'Courier',
    'Helvetica',
    'Times New Roman',
  ];
  Debouncer debouncerGenerateImage = Debouncer(
    const Duration(
      milliseconds: _imageSourceGeneratedStateDurationMilliseconds,
    ),
  );
  @override
  void initState() {
    super.initState();

    loadSavedText().then((_) {
      if (mounted) {
        inputHasChanged();
      }
    });
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _textControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // adapt to screen size layout
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDashboardInputs(),
        Expanded(
          child: PanelStepContent(
            top: _buildActionButtons(),
            center: BusyOverlay(
              isBusy: _isGenerating,
              label: 'Generating...',
              child: buildInteractiveImageViewer(
                _imageGenerated,
                widget.transformationController,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the slider for font size adjustment.
  Widget buildFontSizeSlider() {
    return Row(
      children: [
        SizedBox(
          width: _sizedBoxWidth, // Set a fixed width for the caption
          child: Text(
            'Size ${imageSettings.fontSize.toInt()}',
            style: const TextStyle(fontSize: _textStyleFontSize),
          ),
        ),
        Expanded(
          child: Slider(
            value: imageSettings.fontSize.toDouble(),
            min: _sliderMin,
            max: _sliderMax,
            // One step per whole font size.
            divisions: (_sliderMax - _sliderMin).toInt(),
            label: imageSettings.fontSize.toInt().toString(),
            // Save once the drag ends rather than on every step.
            onChangeEnd: (double value) =>
                savePrefInt(prefKeyFontSize, value.round()),
            onChanged: (value) {
              setState(() {
                // this widget we need to call setState in order to show the UI animation of the slider
                imageSettings.fontSize = value.round().toDouble();
                inputHasChanged();
              });
            },
          ),
        ),
      ],
    );
  }

  /// Builds the dropdown for font selection.
  Widget buildPickFont() {
    return Row(
      children: [
        const SizedBox(
          width:
              _buildPickFontSizedBoxWidth, // Set a fixed width for the caption
          child: Text('Font', style: TextStyle(fontSize: _textStyleFontSize)),
        ),
        DropdownButton<String>(
          value: imageSettings.selectedFont,
          items: availableFonts.map((String value) {
            return DropdownMenuItem<String>(value: value, child: Text(value));
          }).toList(),
          onChanged: (String? newValue) {
            if (newValue != null) {
              // Show the new choice right away, even while generating.
              setState(() {
                imageSettings.selectedFont = newValue;
              });
              savePrefString(prefKeyFont, newValue);
              inputHasChanged();
            }
          },
        ),
      ],
    );
  }

  /// Checks if the given list of text lines contains spaces.
  ///
  /// This method determines whether any of the provided text lines contain
  /// whitespace characters.
  ///
  /// Parameters:
  ///   - [linesOfText]: A list of strings representing text lines to check.
  ///
  /// Returns:
  ///   A boolean value indicating whether spaces were found in the text.
  bool containsSpaces(List<String> linesOfText) {
    for (final line in linesOfText) {
      if (line.contains(' ')) {
        return true;
      }
    }
    return false;
  }

  /// Determines the contrast color for a given color.
  ///
  /// This method calculates an appropriate contrasting color for text display
  /// based on the background color to ensure readability.
  ///
  /// Parameters:
  ///   - [backgroundColor]: The background color for which to determine the contrast color.
  ///
  /// Returns:
  ///   A color that provides good contrast with the input color.
  static Color getContrastColor(Color backgroundColor) {
    // Get luminance directly from the color
    double luminance = backgroundColor.computeLuminance();

    // Return black for bright colors, white for dark colors
    return luminance > _luminanceLimit ? Colors.black : Colors.white;
  }

  /// Checks if the input text has changed.
  ///
  /// This method triggers a debounced update to regenerate the image when text input changes.
  void inputHasChanged() {
    widget.onImagePending();
    if (!_isGenerating) {
      setState(() {
        _isGenerating = true;
      });
    }
    debouncerGenerateImage.run(() {
      _generateImage();
    });
  }

  /// Loads the saved text, font, font size and colors, keeping the current
  /// value of any that was never saved, and shows them.
  Future<void> loadSavedText() async {
    imageSettings.selectedFont = await loadPrefString(prefKeyFont) ?? 'Arial';
    final List<String> textLines = [
      for (int i = 0; i < _textControllers.length; i++)
        await loadPrefString(prefKeyTextLine(i)) ??
            ImageGeneratorInput.defaultTextLines[i],
    ];
    final int? fontSize = await loadPrefInt(prefKeyFontSize);
    final int? foreground = await loadPrefInt(prefKeyForegroundColor);
    final int? background = await loadPrefInt(prefKeyBackgroundColor);
    if (!mounted) {
      return;
    }
    setState(() {
      _setTextLines(textLines);
      if (fontSize != null) {
        imageSettings.fontSize = fontSize.toDouble().clamp(
          _sliderMin,
          _sliderMax,
        );
      }
      if (foreground != null) {
        imageSettings.imageForegroundColor = Color(foreground);
      }
      if (background != null) {
        imageSettings.imageBackgroundColor = Color(background);
      }
      imageSettings.lastUpdated = DateTime.now();
    });
  }

  /// Notifies the parent widget of changes.
  ///
  /// This method sends updated image data and text information to the parent widget
  /// when input changes occur.
  void notify() {
    final List<String> expectedLinesOfText = [
      for (final TextEditingController controller in _textControllers)
        reduceSpaces(controller.text),
    ];

    widget.onImageChanged(
      _imageGenerated,
      expectedLinesOfText,
      imageSettings.selectedFont,
      containsSpaces(expectedLinesOfText),
    );
  }

  /// Displays a color picker dialog.
  ///
  /// This method shows an alert dialog with a color picker widget to allow users
  /// to select a color for text or background.
  ///
  /// Parameters:
  ///   - [context]: The build context for the dialog.
  ///   - [color]: The initial color to display in the picker.
  ///   - [onSelected]: A callback function that is called when a color is selected.
  static Widget pickColor(
    BuildContext context,
    String text,
    Color color,
    Function(Color) onSelected,
  ) {
    return TextButton(
      key: Key('pickColor_$text'),
      onPressed: () => _pickColorDialog(context, color, (Color color) {
        onSelected(color);
      }),
      child: Row(
        spacing: _pickColorRowSpacing,
        children: [
          SizedBox(width: _buildPickFontSizedBoxWidth, child: Text(text)),
          Container(
            // width: 60,
            height: _containerHeight,
            padding: EdgeInsets.symmetric(
              horizontal: _edgeInsetsSymmetricHorizontal,
            ),
            decoration: BoxDecoration(
              color: color,
              border: Border.all(color: Colors.grey),
            ),
            child: Text(
              color
                  .toARGB32()
                  .toRadixString(_toRadixStringRadix)
                  .substring(_substringStart)
                  .toUpperCase(),
              style: TextStyle(color: getContrastColor(color)),
            ),
          ),
        ],
      ),
    );
  }

  /// Removes extra spaces from input text.
  ///
  /// This method replaces multiple consecutive whitespace characters with a single space.
  ///
  /// Parameters:
  ///   - [input]: The input string to process.
  ///
  /// Returns:
  ///   A string with reduced spacing.
  String reduceSpaces(String input) {
    return input.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Restores the default text, font, size and colors, offering to undo it.
  void resetContent() {
    final ImageGeneratorInput previous = imageSettings.clone();
    _applySettings(ImageGeneratorInput.empty());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Text, font, size and colors reset.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            if (mounted) {
              _applySettings(previous);
            }
          },
        ),
      ),
    );
  }

  /// Switches to the generate unit test samples screen.
  ///
  /// This method navigates to the screen where users can generate unit test sample images.
  void switchToGenerateUnitTestSamplesScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const GenerateImagesForUnitTestsScreen(config: TextifyConfig()),
      ),
    );
  }

  /// Switches to the regenerate templates screen.
  ///
  /// This method navigates to the screen where users can regenerate character templates.
  void switchToRegenerateTemplatesScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CharacterGenerationScreen(
          availableFonts: availableFonts,
          // Regenerate the image so that it is read with the new templates.
          onComplete: () => _applySettings(ImageGeneratorInput.empty()),
        ),
      ),
    );
  }

  /// Shows [settings], saves them and regenerates the image.
  void _applySettings(ImageGeneratorInput settings) {
    imageSettings = settings;
    _setTextLines(settings.textLines);
    for (int i = 0; i < settings.textLines.length; i++) {
      savePrefString(prefKeyTextLine(i), settings.textLines[i]);
    }
    savePrefString(prefKeyFont, settings.selectedFont);
    savePrefInt(prefKeyFontSize, settings.fontSize.round());
    savePrefInt(
      prefKeyForegroundColor,
      settings.imageForegroundColor.toARGB32(),
    );
    savePrefInt(
      prefKeyBackgroundColor,
      settings.imageBackgroundColor.toARGB32(),
    );
    setState(() {});
    inputHasChanged();
  }

  /// Builds the reset button and the buttons opening the developer tools.
  Widget _buildActionButtons() {
    return Row(
      spacing: _buildActionButtonsRowSpacing,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Tooltip(
          message: 'Restore the default text, font, size and colors.',
          child: OutlinedButton.icon(
            onPressed: resetContent,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset'),
          ),
        ),
        Tooltip(
          message: 'Generate the sample images used by the unit tests.',
          child: OutlinedButton(
            onPressed: switchToGenerateUnitTestSamplesScreen,
            child: const Text('Unit-test images…'),
          ),
        ),
        Tooltip(
          message: 'Regenerate the character templates from the fonts.',
          child: OutlinedButton(
            onPressed: switchToRegenerateTemplatesScreen,
            child: const Text('Templates…'),
          ),
        ),
      ],
    );
  }

  /// Builds the input dashboard, for customizing, FontSize,FontFamily and text input.
  Widget _buildDashboardInputs() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: _edgeInsetsSymmetricVertical,
      ),
      child: Row(
        spacing: kSpacingLarge,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              spacing: kSpacingSmall,
              children: [
                for (int i = 0; i < _textControllers.length; i++)
                  _buildTextInputLine(i),
              ],
            ),
          ),
          Expanded(
            // Slider  [====================]
            //
            // Font    | Colors Foreground
            //         | Colors Background
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildFontSizeSlider(),
                Wrap(
                  spacing: kSpacingLarge,
                  children: [
                    IntrinsicWidth(child: buildPickFont()),
                    IntrinsicWidth(
                      child: Column(
                        children: [
                          pickColor(
                            context,
                            'Foreground',
                            imageSettings.imageForegroundColor,
                            (Color color) async {
                              setState(() {
                                imageSettings.imageForegroundColor = color;
                                inputHasChanged();
                              });
                              savePrefInt(
                                prefKeyForegroundColor,
                                color.toARGB32(),
                              );
                            },
                          ),
                          pickColor(
                            context,
                            'Background',
                            imageSettings.imageBackgroundColor,
                            (Color color) async {
                              setState(() {
                                imageSettings.imageBackgroundColor = color;
                                inputHasChanged();
                              });
                              savePrefInt(
                                prefKeyBackgroundColor,
                                color.toARGB32(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the TextField editing text line [index] (0-based).
  Widget _buildTextInputLine(int index) {
    final String labelText = 'Line ${index + 1}';
    return TextField(
      controller: _textControllers[index],
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        hintText: 'Enter text for ${labelText.toLowerCase()}',
        labelText: labelText,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        filled: true,
      ),
      onChanged: (text) {
        imageSettings.textLines[index] = text;
        savePrefString(prefKeyTextLine(index), text);
        inputHasChanged();
      },
    );
  }

  /// Builds a quick preview of the text with the selected font and size,
  /// then reports it to the parent.
  Future<void> _generateImage() async {
    final int runId = ++_generateRunId;

    // Coming back to this tab creates a new state without an image, so
    // generate even when the settings did not change.
    if (_imageGenerated == null ||
        lastImageSettingsUseForImageSource != imageSettings) {
      final ImageGeneratorInput settingsUsed = imageSettings.clone();
      ui.Image? newImage;
      Object? failure;
      try {
        newImage = await createColorImageUsingTextPainter(
          fontFamily: settingsUsed.selectedFont,
          backgroundColor: settingsUsed.imageBackgroundColor,
          lines: [
            for (final TextEditingController controller in _textControllers)
              controller.text,
          ],
          textColor: settingsUsed.imageForegroundColor,
          fontSize: settingsUsed.fontSize.toInt(),
        );
      } catch (error) {
        failure = error;
      }
      if (!mounted || runId != _generateRunId) {
        // The inputs changed while generating; a newer request will finish.
        return;
      }
      if (newImage == null) {
        // Keep the previous image; reporting it again ends the pending state.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image generation failed: $failure')),
        );
      } else {
        _imageGenerated = newImage;
        // Stamp both with the same time so that unchanged settings compare
        // equal and do not regenerate the image.
        final DateTime now = DateTime.now();
        imageSettings.lastUpdated = now;
        settingsUsed.lastUpdated = now;
        lastImageSettingsUseForImageSource = settingsUsed;
      }
    }

    setState(() {
      _isGenerating = false;
    });
    notify();
  }

  /// Shows [textLines] in the text fields and stores them in [imageSettings].
  void _setTextLines(List<String> textLines) {
    for (int i = 0; i < _textControllers.length; i++) {
      _textControllers[i].text = textLines[i];
    }
    imageSettings.textLines = List.of(textLines);
  }
}

/// Shows a dialog for picking a color.
///
/// This method displays an AlertDialog with a grid of color swatches. Tapping a
/// swatch passes its color to [onSelected] and closes the dialog.
///
/// Parameters:
///   - [context]: The BuildContext for accessing widget information.
///   - [color]: The initial color to display in the color picker.
///   - [onSelected]: A callback function that receives the selected color.
void _pickColorDialog(
  BuildContext context,
  Color color,
  Function(Color) onSelected,
) {
  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Pick a color'),
        content: SingleChildScrollView(
          child: ColorSwatchPicker(
            selectedColor: color,
            onColorSelected: (Color selected) {
              onSelected(selected);
              Navigator.of(context).pop();
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancel'),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      );
    },
  );
}
