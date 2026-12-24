import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/preferences.dart';
import 'package:textify_dashboard/widgets/custom_interactive_viewer.dart';
import 'package:textify_dashboard/widgets/panel1_content.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// Widget for displaying image source samples.
///
/// Provides a way to select and view sample images for OCR testing.
class ImageSourceSamples extends StatefulWidget {
  const ImageSourceSamples({
    super.key,
    required this.transformationController,
    required this.onImagePending,
    required this.onImageChanged,
  });

  final Function(
    ui.Image?,
    List<String> expectedStrings,
    bool includeSpaceDetection,
  )
  onImageChanged;

  /// Called as soon as another sample is selected, before its image is loaded.
  final VoidCallback onImagePending;
  final TransformationController transformationController;

  @override
  State<ImageSourceSamples> createState() => _ImageSourceSamplesState();
}

class _ImageSourceSamplesState extends State<ImageSourceSamples> {
  int _currentIndex = 0;
  final List<ImageData> imageFileData = [
    ImageData(
      'generated-odd-colors.png',
      // cspell:disable-next-line
      'ABCDEFGHI\nJKLMNOPQR\nSTUVWXYZ 0123456789',
    ),
    ImageData(
      'black-on-white-rounded.png',
      // cspell:disable-next-line
      'ABCDE\nFGHIJ\nKLMN\nOPQRS\nTUVW\nXYZ',
    ),
    ImageData(
      'black-on-white-typewriter.png',
      // cspell:disable-next-line
      'ABCDEFGH\nIJKLMNOP\nQRSTUVWX\nYZ',
    ),
    ImageData(
      'back-on-white-the_example_text.png',
      // cspell:disable-next-line
      'THE EXAMPLE TEXT',
    ),
    ImageData(
      'classy.png',
      // cspell:disable-next-line
      'ABCDE\nFGHIJK\nLMNOP\nQRSTUV\nWXYZ',
    ),
    ImageData(
      'upper-case-alphabet-times-700x490.jpg',
      // cspell:disable-next-line
      'ABCDEFG\nHIJKLMN\nOPQRSTU\nVWXYZ',
    ),
    ImageData(
      'lines-circles.png',
      // cspell:disable-next-line
      'HELLO THIS IS A TEST IN UPPER CASE.\nThis is a normal phrase with number like 123,456.89\nDATES\n2020-01-02\n2021/03/04\n2022.05.05\nThe\nEnd',
    ),
    ImageData(
      'bank_statement.png',
      // cspell:disable-next-line
      'FINO GOLF CLUB, MATOSINHOS\n'
          // cspell:disable-next-line
          'CONTINENTE BOM DIA, MATOSINHOS\n'
          // cspell:disable-next-line
          'WWW.AMAZON.* LS1AK28I5, LUXEMBOURG\n'
          // cspell:disable-next-line
          'REMARKABLE, OSLO\n'
          // cspell:disable-next-line
          'PINGO DOCE MATOSINHO, MATOSINHOS\n'
          // cspell:disable-next-line
          'CONTINENTE BOM DIA, MATOSINHOS\n'
          // cspell:disable-next-line
          'PAD PORT MATO, MATOSINHOS\n'
          // cspell:disable-next-line
          'CASA DAS UTILIDADES, Guimaraes\n'
          // cspell:disable-next-line
          'EUROLOJA MATOSINHOS, MATOSINHOS\n'
          // cspell:disable-next-line
          'CORES SABORES BOLHAO, PORTO\n'
          // cspell:disable-next-line
          'Tuca Cha E Cafe, PORTO',
    ),
    ImageData('bank-statement.png', ''),
    ImageData('chase.webp', ''),
    ImageData(
      'the-quick-brown-fox.png',
      'THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG\nThe quick brown fox jumps over the lazy dog\n2025-12-31',
    ),
    // --- 10 generated test images ---
    ImageData(
      'address-block.png',
      '350 MAIN STREET\nSAN FRANCISCO, CA 94105\nUNITED STATES',
    ),
    ImageData(
      'receipt-items.png',
      'ITEM QTY PRICE\nWidget A 3 12.99\nWidget B 1 7.50\nGadget C 2 24.00\nTOTAL 57.48',
    ),
    ImageData(
      'mixed-case-sentence.png',
      'OpenAI Released GPT In 2020.\nVersion 4 Arrived In March 2023.',
    ),
    ImageData('single-line-large.png', 'WAREHOUSE PICKUP 9AM'),
    ImageData(
      'numbers-grid.png',
      '1001 2002 3003\n4004 5005 6006\n7007 8008 9009',
    ),
    ImageData(
      'small-text-dense.png',
      'Name: John Smith\nDate: 2025-06-15\nReference: TX-98432\nAmount: 1,250.75\nStatus: CONFIRMED',
    ),
    ImageData(
      'uppercase-short-words.png',
      'GO BIG OR GO HOME\nBE THE BEST YOU CAN BE',
    ),
    ImageData(
      'title-case-names.png',
      'Alice Johnson\nBob Williams\nCharlie Brown',
    ),
    ImageData(
      'codes-and-ids.png',
      'ORD-20250615-0042\nSKU: AB12CD34EF56\nLOT: 2025/Q2/BATCH07',
    ),
    ImageData(
      'paragraph-helvetica.png',
      'Payment received on 03/15/2025.\nYour balance is now 0.00 USD.\nThank you for your purchase.',
    ),
  ];
  @override
  void initState() {
    super.initState();
    _loadLastIndex();
  }

  @override
  Widget build(BuildContext context) {
    return PanelStepContent(
      top: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: kSpacingLarge,
        children: [
          Tooltip(
            message: 'Previous sample',
            child: OutlinedButton(
              onPressed: _currentIndex > 0
                  ? () {
                      _changeIndex(_currentIndex - 1);
                    }
                  : null,
              child: const Icon(Icons.arrow_back),
            ),
          ),
          // Every sample by number and name, to jump straight to one.
          DropdownButton<int>(
            value: _currentIndex,
            items: [
              for (int i = 0; i < imageFileData.length; i++)
                DropdownMenuItem<int>(
                  value: i,
                  child: Text(
                    '${i + 1}. ${imageFileData[i].file}'
                    '${imageFileData[i].expected.isEmpty ? ' (no expected text)' : ''}',
                  ),
                ),
            ],
            onChanged: (int? index) {
              if (index != null && index != _currentIndex) {
                _changeIndex(index);
              }
            },
          ),
          Tooltip(
            message: 'Next sample',
            child: OutlinedButton(
              onPressed: _currentIndex < imageFileData.length - 1
                  ? () {
                      _changeIndex(_currentIndex + 1);
                    }
                  : null,
              child: const Icon(Icons.arrow_forward),
            ),
          ),
        ],
      ),
      center: CustomInteractiveViewer(
        transformationController: widget.transformationController,
        child: Image.asset(
          getSampleAssetName(_currentIndex),
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  /// Gets the sample asset name for a given index.
  ///
  /// This method returns the name of the asset file corresponding to the specified sample index.
  String getSampleAssetName(int index) {
    index = index.clamp(0, imageFileData.length - 1);
    return 'assets/samples/${imageFileData[index].file}';
  }

  /// Gets the sample expected text for a given index.
  ///
  /// This method returns the expected text associated with the specified sample index.
  List<String> getSampleExpectedText(int index) {
    index = index.clamp(0, imageFileData.length - 1);
    if (imageFileData[index].expected.isEmpty) {
      return [];
    } else {
      return imageFileData[index].expected.split('\n');
    }
  }

  /// Gets the UI image from an asset path.
  ///
  /// This method loads and returns a UI image from the specified asset path.
  Future<ui.Image> getUiImageFromAsset(String assetPath) async {
    // Load the asset as a byte array
    final ByteData data = await rootBundle.load(assetPath);
    return fromBytesToImage(data.buffer.asUint8List());
  }

  void _changeIndex(int newIndex) {
    widget.onImagePending();
    setState(() {
      _currentIndex = newIndex;
    });
    _saveLastIndex();
    _loadCurrentImage();
  }

  /// Loads the selected sample and reports it, or reports no image when the
  /// sample cannot be loaded.
  void _loadCurrentImage() async {
    final int index = _currentIndex;
    ui.Image? image;
    Object? failure;
    try {
      image = await getUiImageFromAsset(getSampleAssetName(index));
    } catch (error) {
      failure = error;
    }
    if (!mounted || index != _currentIndex) {
      // Another sample was selected while this one was loading.
      return;
    }
    if (image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load sample: $failure')),
      );
      // Report no image so the previous sample's results are cleared.
      widget.onImageChanged(null, [], true);
      return;
    }
    widget.onImageChanged(image, getSampleExpectedText(index), true);
  }

  /// Shows the sample selected last time, or the first one, and loads it.
  Future<void> _loadLastIndex() async {
    final int lastIndex = await loadPrefInt(prefKeyLastSampleIndex) ?? 0;
    if (mounted) {
      setState(() {
        // The list of samples may have shrunk since the index was saved.
        _currentIndex = lastIndex.clamp(0, imageFileData.length - 1);
      });
    }
    _loadCurrentImage();
  }

  Future<void> _saveLastIndex() async {
    await savePrefInt(prefKeyLastSampleIndex, _currentIndex);
  }
}

/// Data class for image information.
///
/// Holds information about a specific image including its path and expected text.
class ImageData {
  ImageData(this.file, this.expected);

  final String expected;
  final String file;
}
