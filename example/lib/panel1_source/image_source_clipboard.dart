import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:textify_dashboard/panel1_source/debounce.dart';
import 'package:textify_dashboard/panel1_source/panel1_content.dart';

import '../../widgets/custom_interactive_viewer.dart';
import '../../widgets/image_viewer.dart';

const double _edgeInsetsAllValue = 8.0;
const double _rowSpacing = 10;

/// Clipboard image source panel.
///
/// Reads image bytes from the system clipboard using `pasteboard`, shows a preview,
/// and persists the last image in SharedPreferences. Clipboard image support varies
/// by platform, and the clipboard must contain valid image data.
class ImageSourceClipboard extends StatefulWidget {
  const ImageSourceClipboard({
    super.key,
    required this.transformationController,
    required this.onImageChanged,
  });

  final Function(ui.Image?) onImageChanged;
  final TransformationController transformationController;

  @override
  State<ImageSourceClipboard> createState() => _ImageSourceClipboardState();
}

class _ImageSourceClipboardState extends State<ImageSourceClipboard> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _loadSavedImage();
  }

  @override
  Widget build(BuildContext context) {
    return PanelStepContent(
      // Paste button
      top: Padding(
        padding: const EdgeInsets.all(_edgeInsetsAllValue),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _rowSpacing,
          children: [
            OutlinedButton.icon(
              label: Text('Paste'),
              icon: const Icon(Icons.paste),
              onPressed: () async {
                final Uint8List? bytes = await Pasteboard.image;
                if (bytes != null) {
                  if (context.mounted) {
                    _clipboardToImage(context, bytes);
                  }
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('No image found in clipboard.'),
                      ),
                    );
                  }
                }
              },
            ),
            OutlinedButton.icon(
              label: Text('Clear'),
              icon: const Icon(Icons.clear),
              onPressed: () async {
                if (mounted) {
                  await _updateImageFromBytes(Uint8List(0));
                  setState(() {});
                }
                widget.onImageChanged(null); // Notify image cleared
              },
            ),
          ],
        ),
      ),
      // Display image
      center: _buildDisplayImage(),
    );
  }

  Widget _buildDisplayImage() {
    return _image == null
        ? const Center(child: Text('No image pasted'))
        : CustomInteractiveViewer(
            transformationController: widget.transformationController,
            child: ImageViewer(image: _image!),
          );
  }

  void _clipboardToImage(BuildContext context, Uint8List bytes) async {
    try {
      // Update state with image bytes from clipboard
      await _updateImageFromBytes(bytes);
      setState(() {});

      // Notify the widget's parent about the image change
      widget.onImageChanged(_image);

      // Save the image bytes to SharedPreferences
      await _saveImageToPrefs(bytes);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to decode image from clipboard.'),
          ),
        );
      }
    }
  }

  Future<void> _loadSavedImage() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedImage = prefs.getString('clipboard_image');
    if (savedImage != null) {
      final Uint8List savedImageBytes = base64Decode(savedImage);
      await _updateImageFromBytes(savedImageBytes);
      setState(() {});
      widget.onImageChanged(_image);
    }
  }

  Future<void> _saveImageToPrefs(Uint8List bytes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('clipboard_image', base64Encode(bytes));
  }

  Future<void> _updateImageFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) {
      _image = null;
    } else {
      _image = await fromBytesToImage(bytes);
    }
  }
}
