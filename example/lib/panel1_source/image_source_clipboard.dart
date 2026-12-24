import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:textify_dashboard/core/debounce.dart';
import 'package:textify_dashboard/core/preferences.dart';
import 'package:textify_dashboard/widgets/image_viewer.dart';
import 'package:textify_dashboard/widgets/panel1_content.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// Clipboard image source panel.
///
/// Reads image bytes from the system clipboard using `pasteboard`, shows a preview,
/// and persists the last image in SharedPreferences. Clipboard image support varies
/// by platform, and the clipboard must contain valid image data.
class ImageSourceClipboard extends StatefulWidget {
  const ImageSourceClipboard({
    super.key,
    required this.transformationController,
    required this.onImagePending,
    required this.onImageChanged,
  });

  final Function(ui.Image?) onImageChanged;

  /// Called as soon as a paste starts, before the pasted image is decoded.
  final VoidCallback onImagePending;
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
        padding: const EdgeInsets.all(kPadding),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: kSpacingSmall,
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
                // Forget the saved image too, or it would be back next launch.
                await removePref(prefKeyClipboardImage);
                await _updateImageFromBytes(Uint8List(0));
                if (!mounted) {
                  return;
                }
                setState(() {});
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
    return buildInteractiveImageViewer(
      _image,
      widget.transformationController,
      placeholder: const Center(child: Text('No image pasted')),
    );
  }

  /// Converts clipboard data to an image.
  ///
  /// This method handles the process of reading image data from the clipboard
  /// and converting it into a usable ui.Image object.
  ///
  /// Parameters:
  ///   - [context]: The BuildContext for accessing widget information.
  ///   - [bytes]: The Uint8List containing the clipboard image data.
  void _clipboardToImage(BuildContext context, Uint8List bytes) async {
    widget.onImagePending();
    try {
      // Update state with image bytes from clipboard
      await _updateImageFromBytes(bytes);
      if (!mounted) {
        return;
      }
      setState(() {});

      // Notify the widget's parent about the image change
      widget.onImageChanged(_image);

      // Save the image bytes to SharedPreferences
      await _saveImageToPrefs(bytes);
    } catch (_) {
      // Keep the previous image: report it again to end the pending state.
      widget.onImageChanged(_image);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to decode image from clipboard.'),
          ),
        );
      }
    }
  }

  /// Loads a saved image from preferences.
  ///
  /// This method retrieves previously saved clipboard image data from SharedPreferences
  /// and loads it into the widget for display.
  Future<void> _loadSavedImage() async {
    final String? savedImage = await loadPrefString(prefKeyClipboardImage);
    if (savedImage != null) {
      final Uint8List savedImageBytes = base64Decode(savedImage);
      await _updateImageFromBytes(savedImageBytes);
    }
    if (!mounted) {
      return;
    }
    setState(() {});
    // Always report, even without a saved image, so the results of the
    // previously selected source are cleared.
    widget.onImageChanged(_image);
  }

  Future<void> _saveImageToPrefs(Uint8List bytes) async {
    await savePrefString(prefKeyClipboardImage, base64Encode(bytes));
  }

  Future<void> _updateImageFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) {
      _image = null;
    } else {
      _image = await fromBytesToImage(bytes);
    }
  }
}
