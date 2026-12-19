import 'dart:ui' as ui;

import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/generate_samples/generate_image.dart';
import 'package:textify_dashboard/generate_samples/generate_unit_test_sample_images.dart';
import 'package:textify_dashboard/panel1_source/debounce.dart';
import 'package:textify_dashboard/panel1_source/image_generator_input.dart';
import 'package:textify_dashboard/panel1_source/panel1_content.dart';
import 'package:textify_dashboard/panel1_source/update_character_definitions.dart';
import 'package:textify_dashboard/widgets/custom_interactive_viewer.dart';

const int _durationMilliseconds = 700;
const int _imageSourceGeneratedStateDurationMilliseconds = 400;
const double _edgeInsetsSymmetricVertical = 20.0;
const double _rowSpacing = 20;
const double _columnSpacing = 10;
const double _wrapSpacing = 20;
const double _sizedBoxWidth = 80;
const double _textStyleFontSize = 16;
const double _sliderMin = 10;
const double _sliderMax = 100;
const int _sliderDivisions = 100;
const double _buildPickFontSizedBoxWidth = 100;
const double _pickColorRowSpacing = 5;
const double _containerHeight = 20;
const double _edgeInsetsSymmetricHorizontal = 5;
const int _toRadixStringRadix = 16;
const int _substringStart = 2;
const double _luminanceLimit = 0.5;
const double _buildActionButtonsRowSpacing = 10;
const double _buildActionButtonsSizedBoxWidth = 150;

ImageGeneratorInput imageSettings = ImageGeneratorInput.empty();

ImageGeneratorInput lastImageSettingsUseForImageSource =
    ImageGeneratorInput.empty();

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
    required this.onImageChanged,
  });

  final Function(
    ui.Image? image,
    List<String> expectedCharacters,
    String fontName,
    bool includeSpaceDetections,
  )
  onImageChanged;

  final TransformationController transformationController;

  @override
  State<ImageSourceGenerated> createState() => _ImageSourceGeneratedState();
}

class _ImageSourceGeneratedState extends State<ImageSourceGenerated> {
ui.Image? _imageGenerated;
final TextEditingController _textControllerLine1 = TextEditingController();
final TextEditingController _textControllerLine2 = TextEditingController();
final TextEditingController _textControllerLine3 = TextEditingController();
List<String> availableFonts = [
    'Arial',
    'Courier',
    'Helvetica',
    'Times New Roman',
  ];
Debouncer debouncer = Debouncer(
    const Duration(milliseconds: _durationMilliseconds),
  );
Debouncer debouncerGenerateImage = Debouncer(
    const Duration(
      milliseconds: _imageSourceGeneratedStateDurationMilliseconds,
    ),
  );
@override
  void initState() {
    super.initState();

    loadSavedText().then((_) {
      setState(() {
        inputHasChanged();
      });
    });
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
            center: _imageGenerated == null
                ? Center(child: Text('Loading...'))
                : CustomInteractiveViewer(
                    transformationController: widget.transformationController,
                    child: RawImage(
                      image: _imageGenerated,
                      width: _imageGenerated!.width.toDouble(),
                      height: _imageGenerated!.height.toDouble(),
                      fit: BoxFit.contain,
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
            'FontSize ${imageSettings.fontSize}',
            style: const TextStyle(fontSize: _textStyleFontSize),
          ),
        ),
        Expanded(
          child: Slider(
            value: imageSettings.fontSize.toDouble(),
            min: _sliderMin,
            max: _sliderMax,
            divisions: _sliderDivisions,
            label: imageSettings.fontSize.toString(),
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
          child: Text('Type', style: TextStyle(fontSize: _textStyleFontSize)),
        ),
        DropdownButton<String>(
          value: imageSettings.selectedFont,
          items: availableFonts.map((String value) {
            return DropdownMenuItem<String>(value: value, child: Text(value));
          }).toList(),
          onChanged: (String? newValue) {
            if (newValue != null) {
              imageSettings.selectedFont = newValue;
              saveText('font', newValue);
              inputHasChanged();
            }
          },
        ),
      ],
    );
  }
/// Builds a TextField for text input.
  Widget buildTextInputLine1() {
    return _buildTextInputLine(_textControllerLine1, 'textLine1', 'Line 1');
  }
/// Builds a TextField for text input.
  Widget buildTextInputLine2() {
    return _buildTextInputLine(_textControllerLine2, 'textLine2', 'Line 2');
  }
/// Builds a TextField for text input.
  Widget buildTextInputLine3() {
    return _buildTextInputLine(_textControllerLine3, 'textLine3', 'Line 3');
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
    debouncerGenerateImage.run(() {
      _generateImage();
    });
  }
/// Loads saved text from persistent storage.
///
/// This method retrieves previously saved text input values from shared preferences
/// and updates the UI accordingly.
Future<void> loadSavedText() async {
    final prefs = await SharedPreferences.getInstance();
    imageSettings.selectedFont = prefs.getString('font') ?? 'Arial';
    final textLine1 =
        prefs.getString('textLine1') ?? imageSettings.defaultTextLine1;
    final textLine2 =
        prefs.getString('textLine2') ?? imageSettings.defaultTextLine2;
    final textLine3 =
        prefs.getString('textLine3') ?? imageSettings.defaultTextLine2;
    setState(() {
      _textControllerLine1.text = textLine1;
      _textControllerLine2.text = textLine2;
      _textControllerLine3.text = textLine3;
      imageSettings.defaultTextLine1 = textLine1;
      imageSettings.defaultTextLine2 = textLine2;
      imageSettings.defaultTextLine3 = textLine3;
      imageSettings.lastUpdated = DateTime.now();
    });
  }
/// Notifies the parent widget of changes.
///
/// This method sends updated image data and text information to the parent widget
/// when input changes occur.
void notify() {
    debouncer.run(() {
      final List<String> expectedLinesOfText = [
        reduceSpaces(_textControllerLine1.text),
        reduceSpaces(_textControllerLine2.text),
        reduceSpaces(_textControllerLine3.text),
      ];

      widget.onImageChanged(
        _imageGenerated,
        expectedLinesOfText,
        imageSettings.selectedFont,
        containsSpaces(expectedLinesOfText),
      );
    });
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
void resetContent() async {
    imageSettings = ImageGeneratorInput.empty();
    _textControllerLine1.text = imageSettings.defaultTextLine1;
    _textControllerLine2.text = imageSettings.defaultTextLine2;
    _textControllerLine3.text = imageSettings.defaultTextLine3;

    // Save the reset text
    saveText('textLine1', imageSettings.defaultTextLine1);
    saveText('textLine2', imageSettings.defaultTextLine2);
    saveText('textLine3', imageSettings.defaultTextLine3);

    // Let the parent know Trigger image regeneration
    setState(() {
      _generateImage();
    });
  }
Future<void> saveText(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
void switchToGenerateUnitTestSamplesScreen() {
    Textify textify = Textify();
    textify.init();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            GenerateImagesForUnitTestsScreen(textify: textify),
      ),
    );
  }
void switchToRegenerateTemplatesScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CharacterGenerationScreen(
          availableFonts: availableFonts,
          onComplete: () {
            resetContent();
          },
        ),
      ),
    );
  }
Widget _buildActionButtons() {
    return Row(
      spacing: _buildActionButtonsRowSpacing,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: _buildActionButtonsSizedBoxWidth,
          child: OutlinedButton(
            onPressed: resetContent,
            child: const Text('Reset'),
          ),
        ),
        SizedBox(
          width: _buildActionButtonsSizedBoxWidth,
          child: OutlinedButton(
            onPressed: switchToGenerateUnitTestSamplesScreen,
            child: const Text('UnitTests'),
          ),
        ),
        SizedBox(
          width: _buildActionButtonsSizedBoxWidth,
          child: OutlinedButton(
            onPressed: switchToRegenerateTemplatesScreen,
            child: const Text('Templatize'),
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
        spacing: _rowSpacing,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              spacing: _columnSpacing,
              children: [
                buildTextInputLine1(),
                buildTextInputLine2(),
                buildTextInputLine3(),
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
                  spacing: _wrapSpacing,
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
/// Builds a TextField for text input.
  Widget _buildTextInputLine(TextEditingController controller, String key, String labelText) {
    return TextField(
      controller: controller,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        hintText: 'Enter text for line 1',
        labelText: 'Line 1',
        fillColor: Colors.black,
        filled: true,
      ),
      onChanged: (text) {
        // Update the appropriate setting based on the key
        switch(key) {
          case 'textLine1':
            imageSettings.defaultTextLine1 = text;
            saveText('textLine1', text);
            break;
          case 'textLine2':
            imageSettings.defaultTextLine2 = text;
            saveText('textLine2', text);
            break;
          case 'textLine3':
            imageSettings.defaultTextLine3 = text;
            saveText('textLine3', text);
            break;
        }
        inputHasChanged();
      },
    );
  }
/// Builds a quick preview of the text with the selected font and size.
  Future<void> _generateImage() async {
    if (lastImageSettingsUseForImageSource != imageSettings) {
      await createColorImageUsingTextPainter(
        fontFamily: imageSettings.selectedFont,
        backgroundColor: imageSettings.imageBackgroundColor,
        text1: _textControllerLine1.text,
        textColor1: imageSettings.imageForegroundColor,
        text2: _textControllerLine2.text,
        textColor2: imageSettings.imageForegroundColor,
        text3: _textControllerLine3.text,
        textColor3: imageSettings.imageForegroundColor,
        fontSize: imageSettings.fontSize.toInt(),
      ).then((newImageSource) {
        _imageGenerated = newImageSource;
        imageSettings.lastUpdated = DateTime.now();
        lastImageSettingsUseForImageSource = imageSettings.clone();
        notify();
      });
    }
  }
}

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
          child: ColorPicker(
            pickerColor: color,
            onColorChanged: (color) {
              onSelected(color);
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Got it'),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      );
    },
  );
}
