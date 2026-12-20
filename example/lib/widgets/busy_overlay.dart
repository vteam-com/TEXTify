import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

/// Opacity of the content while it is out of date.
const double _staleOpacity = 0.25;

/// Duration of the fade between the busy and idle states.
const Duration _fadeDuration = Duration(milliseconds: 200);

/// Shows [child] dimmed, with an animated activity indicator on top, while
/// [isBusy] is true.
///
/// Use it around content that is being recomputed: the previous result stays
/// visible for context but is clearly marked as out of date, and cannot be
/// interacted with until the new result arrives.
class BusyOverlay extends StatelessWidget {
  /// Creates a busy overlay around [child].
  const BusyOverlay({
    super.key,
    required this.isBusy,
    required this.child,
    this.label = 'Processing...',
  });

  /// The content to show, dimmed while [isBusy].
  final Widget child;

  /// Whether [child] is being recomputed.
  final bool isBusy;

  /// Text shown under the activity indicator.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedOpacity(
          opacity: isBusy ? _staleOpacity : 1,
          duration: _fadeDuration,
          child: IgnorePointer(ignoring: isBusy, child: child),
        ),
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: isBusy ? 1 : 0,
            duration: _fadeDuration,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: kSpacingSmall,
              children: [
                CupertinoActivityIndicator(
                  radius: kActivityIndicatorRadius,
                  animating: isBusy,
                ),
                Text(label),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
