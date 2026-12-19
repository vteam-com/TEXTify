import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:textify_dashboard/panel1_source/image_source_clipboard.dart';
import 'package:textify_dashboard/panel1_source/image_source_generated.dart';
import 'package:textify_dashboard/panel1_source/image_source_samples.dart';

export 'package:textify_dashboard/panel1_source/panel1_content.dart';

const int _buildContentValue = 2;
const int _indexLimit = 2;

/// Panel step 1 source widget.
///
/// Allows users to select the source of images for OCR processing (Generate, Samples, Clipboard).
class PanelStep1Source extends StatefulWidget {
  const PanelStep1Source({
    super.key,
    required this.transformationController,
    required this.onSourceChanged,
  });

  final Function(
    ui.Image? imageSelected,
    List<String> expectedText,
    String fontName,
    bool includeSpaceDetection,
  )
  onSourceChanged;
  final TransformationController transformationController;

  @override
  State<PanelStep1Source> createState() => _PanelStep1SourceState();
}

// Choice of Images sources
final List<String> tabSourceViews = ['Generate', 'Samples', 'Clipboard'];

int lastestSourceViewIndex = 0;

String sourceTitle() {
  return 'Source - "${tabSourceViews[lastestSourceViewIndex]}"';
}

/// State class for panel step 1 source.
///
/// Manages the state of the panel step 1 source widget including tab selection and image handling.
class _PanelStep1SourceState extends State<PanelStep1Source>
    with SingleTickerProviderStateMixin {
  List<String> _expectedText = [];
  String _fontName = 'Font???';
  ui.Image? _imageSelected;
  bool _includeSpaceDetection = true;
  late TabController _tabController;
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: tabSourceViews.length, vsync: this);
    _loadLastTab();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext context) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TabBar(
              isScrollable: true,
              controller: _tabController,
              tabs: tabSourceViews.map((String e) => Tab(text: e)).toList(),
              onTap: (index) {
                // TabBar already animates the controller to the tapped index.
                _saveLastTab(index);
                widget.onSourceChanged(
                  _imageSelected,
                  _expectedText,
                  _fontName,
                  _includeSpaceDetection,
                );
              },
            ),
            IntrinsicHeight(child: _buildContent()),
          ],
        );
      },
    );
  }

  Widget _buildContent() {
    switch (_tabController.index) {
      // Image source is from Samples
      case 1:
        return ImageSourceSamples(
          transformationController: widget.transformationController,
          onImageChanged:
              (
                ui.Image? image,
                List<String> expectedText,
                bool includeSpaceDetection,
              ) async {
                // async call back we must double check that the user is still on the same Tab
                if (_tabController.index == 1) {
                  _imageSelected = image;
                  _expectedText = expectedText;
                  _includeSpaceDetection = expectedText.any(
                    (string) => string.contains(' '),
                  );

                  if (mounted) {
                    setState(() {
                      widget.onSourceChanged(
                        _imageSelected,
                        _expectedText,
                        _fontName,
                        _includeSpaceDetection,
                      );
                    });
                  }
                }
              },
        );

      // Image source is from the Clipboard
      case _buildContentValue:
        return ImageSourceClipboard(
          transformationController: widget.transformationController,
          onImageChanged: (ui.Image? newImage) {
            // async call back we must double check that the user is still on the same Tab
            if (_tabController.index == _indexLimit) {
              _imageSelected = newImage;
              _expectedText = [];
              _includeSpaceDetection = true;
              if (mounted) {
                setState(() {
                  widget.onSourceChanged(
                    _imageSelected,
                    _expectedText,
                    _fontName,
                    _includeSpaceDetection,
                  );
                });
              }
            }
          },
        );

      // Image source is Generated
      case 0:
      default:
        return ImageSourceGenerated(
          transformationController: widget.transformationController,
          onImageChanged:
              (
                ui.Image? newImage,
                List<String> expectedText,
                String fontName,
                bool includeSpaceDetections,
              ) {
                // async call back we must double check that the user is still on the same Tab
                if (_tabController.index == 0) {
                  _imageSelected = newImage;
                  _expectedText = expectedText;
                  _fontName = fontName;

                  if (mounted) {
                    setState(() {
                      widget.onSourceChanged(
                        _imageSelected,
                        _expectedText,
                        _fontName,
                        _includeSpaceDetection,
                      );
                    });
                  }
                }
              },
        );
    }
  }

  Future<void> _loadLastTab() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      // The panel may have been collapsed (and this state disposed) while
      // waiting on SharedPreferences; the controller is no longer usable.
      return;
    }
    lastestSourceViewIndex = (prefs.getInt('last_tab_index') ?? 0).clamp(
      0,
      tabSourceViews.length - 1,
    );
    setState(() {
      // Jump (no animation) so the content below matches the restored tab.
      _tabController.index = lastestSourceViewIndex;
    });
  }

  Future<void> _saveLastTab(int index) async {
    lastestSourceViewIndex = index;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_tab_index', lastestSourceViewIndex);
  }
}
