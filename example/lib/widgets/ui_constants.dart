// Shared layout and styling values used across the dashboard.

/// Default padding around content.
const double kPadding = 8.0;

/// Corner radius of rounded containers.
const double kBorderRadius = 8.0;

/// Small gap between items in a row, column or wrap.
const double kSpacingSmall = 10.0;

/// Large gap between items in a row, column or wrap.
const double kSpacingLarge = 20.0;

/// Font size of titles and labels.
const double kTitleFontSize = 20.0;

/// Radius of the busy (activity) indicator.
const double kActivityIndicatorRadius = 20.0;

/// Alpha (0..255) used for translucent backgrounds.
const int kTranslucentAlpha = 100;

/// Number of decimals shown for match scores.
const int kScoreFractionDigits = 2;

/// Delay before reprocessing after the user stops changing inputs. Results of
/// out-of-date runs are discarded, so this only needs to absorb slider drags.
const Duration kDebounceDuration = Duration(milliseconds: 400);

/// Window width from which the source and the results sit side by side.
const double kWideLayoutMinWidth = 1200;

/// Window height from which the panels share the window height instead of
/// scrolling; below it each expanded panel gets [kScrollPanelHeight].
const double kFillLayoutMinHeight = 900;

/// Height of an expanded panel when the panels scroll instead of sharing
/// the window height.
const double kScrollPanelHeight = 700;

/// Font size of secondary text: hints, captions and values beside controls.
const double kCaptionFontSize = 12.0;
