import 'package:shared_preferences/shared_preferences.dart';

// Keys of every value the dashboard persists in SharedPreferences.

/// Whether the "Source" panel is expanded.
const String prefKeyExpandedSource = 'expanded_source';

/// Whether the "Artifacts found" panel is expanded.
const String prefKeyExpandedFound = 'expanded_found';

/// Whether the "Results" panel is expanded.
const String prefKeyExpandedResults = 'expanded_results';

/// Whether dictionary correction is applied to the results.
const String prefKeyApplyDictionary = 'apply_dictionary';

/// The last selected image source tab.
const String prefKeyLastTabIndex = 'last_tab_index';

/// The last selected sample image.
const String prefKeyLastSampleIndex = 'last_sample_index';

/// The last image pasted from the clipboard, base64 encoded.
const String prefKeyClipboardImage = 'clipboard_image';

/// The font used to generate the source image.
const String prefKeyFont = 'font';

/// The font size used to generate the source image.
const String prefKeyFontSize = 'font_size';

/// The text color of the generated source image, as ARGB.
const String prefKeyForegroundColor = 'foreground_color';

/// The background color of the generated source image, as ARGB.
const String prefKeyBackgroundColor = 'background_color';

/// The key of generated text line [index] (0-based): `textLine1`, `textLine2`…
String prefKeyTextLine(int index) => 'textLine${index + 1}';

/// Loads the int stored under [key], or null when none is stored.
Future<int?> loadPrefInt(String key) async =>
    (await SharedPreferences.getInstance()).getInt(key);

/// Stores [value] under [key].
Future<void> savePrefInt(String key, int value) async =>
    (await SharedPreferences.getInstance()).setInt(key, value);

/// Loads the string stored under [key], or null when none is stored.
Future<String?> loadPrefString(String key) async =>
    (await SharedPreferences.getInstance()).getString(key);

/// Stores [value] under [key].
Future<void> savePrefString(String key, String value) async =>
    (await SharedPreferences.getInstance()).setString(key, value);

/// Removes the value stored under [key], if any.
Future<void> removePref(String key) async =>
    (await SharedPreferences.getInstance()).remove(key);
