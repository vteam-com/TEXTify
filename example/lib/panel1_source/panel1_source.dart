import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/core/preferences.dart';
import 'package:textify_dashboard/panel1_source/image_source_clipboard.dart';
import 'package:textify_dashboard/panel1_source/image_source_generated.dart';
import 'package:textify_dashboard/panel1_source/image_source_samples.dart';

export 'package:textify_dashboard/widgets/panel1_content.dart';

const int _buildContentValue = 2;
const int _indexLimit = 2;

/// Panel step 1 source widget.
///
/// Allows users to select the source of images for OCR processing (Generate, Samples, Clipboard).
class PanelStep1Source extends StatefulWidget {
  const PanelStep1Source({
    super.key,
    required this.transformationController,
    required this.onSourcePending,
    required this.onSourceChanged,
    required this.onTabChanged,
  });

  final Function(
    ui.Image? imageSelected,
    List<String> expectedText,
    String fontName,
    bool includeSpaceDetection,
  )
  onSourceChanged;

  /// Called as soon as the source starts changing, before the new image is
  /// ready, so that results computed from the previous image can be marked as
  /// out of date.
  final VoidCallback onSourcePending;

  /// Called when another source tab is shown, so that [sourceTabName] can be
  /// displayed again.
  final VoidCallback onTabChanged;
  final TransformationController transformationController;

  @override
  State<PanelStep1Source> createState() => _PanelStep1SourceState();
}

// Choice of Images sources
final List<String> tabSourceViews = ['Generate', 'Samples', 'Clipboard'];

int lastestSourceViewIndex = 0;

/// The name of the selected image source tab.
String sourceTabName() => tabSourceViews[lastestSourceViewIndex];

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
      builder: (_) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TabBar(
              isScrollable: true,
              controller: _tabController,
              tabs: tabSourceViews.map((String e) => Tab(text: e)).toList(),
              onTap: (index) {
                if (index == lastestSourceViewIndex) {
                  // Re-tapping the current tab keeps the same source widget,
                  // which will not report a new image.
                  return;
                }
                // TabBar already animates the controller to the tapped index.
                _saveLastTab(index);
                // The newly shown source loads its image and reports it
                // through onSourceChanged; until then the results are stale.
                widget.onSourcePending();
                widget.onTabChanged();
                setState(() {});
              },
            ),
            // The selected source takes the rest of the panel's height.
            Expanded(child: _buildContent()),
          ],
        );
      },
    );
  }

  /// Builds the content based on the selected tab.
  ///
  /// This method returns different widgets depending on which tab is currently selected:
  /// - Tab 0: ImageSourceGenerated for creating custom images
  /// - Tab 1: ImageSourceSamples for using pre-defined sample images
  /// - Tab 2: ImageSourceClipboard for using clipboard images
  Widget _buildContent() {
    switch (_tabController.index) {
      // Image source is from Samples
      case 1:
        return ImageSourceSamples(
          transformationController: widget.transformationController,
          onImagePending: widget.onSourcePending,
          onImageChanged:
              (ui.Image? image, List<String> expectedText, bool _) async {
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
          onImagePending: widget.onSourcePending,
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
          onImagePending: widget.onSourcePending,
          onImageChanged:
              (
                ui.Image? newImage,
                List<String> expectedText,
                String fontName,
                bool _,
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

  /// Loads the last used tab from SharedPreferences.
  ///
  /// This method retrieves the previously selected tab index from local storage
  /// and restores it when the widget is initialized. It ensures that users
  /// return to their previous tab selection on app restart.
  Future<void> _loadLastTab() async {
    final int lastTab = await loadPrefInt(prefKeyLastTabIndex) ?? 0;
    // Changing the index makes the scrollable TabBar center the selected tab,
    // which needs its viewport to be laid out. SharedPreferences can resolve
    // before the first layout, so wait for the current frame to complete.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) {
      // The panel may have been collapsed (and this state disposed) while
      // waiting; the controller is no longer usable.
      return;
    }
    lastestSourceViewIndex = lastTab.clamp(0, tabSourceViews.length - 1);
    setState(() {
      // Jump (no animation) so the content below matches the restored tab.
      _tabController.index = lastestSourceViewIndex;
    });
    widget.onTabChanged();
  }

  Future<void> _saveLastTab(int index) async {
    lastestSourceViewIndex = index;
    await savePrefInt(prefKeyLastTabIndex, lastestSourceViewIndex);
  }
}
