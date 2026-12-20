import 'package:shared_preferences/shared_preferences.dart';
import 'package:textify_dashboard/core/preferences.dart';

/// Manages the application settings, including user preferences stored in SharedPreferences.
class Settings {
  bool isExpandedArtifactFound = true;
  bool isExpandedResults = true;
  bool isExpandedSource = true;
  bool applyDictionary = false;

  /// Loads the application settings from the device's SharedPreferences.
  /// This method reads the stored values for various settings, such as
  /// whether certain UI elements should be expanded, and whether the
  /// dictionary should be applied. If no stored value is found, the
  /// method uses default values.
  Future<void> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    isExpandedSource = prefs.getBool(prefKeyExpandedSource) ?? true;
    isExpandedArtifactFound = prefs.getBool(prefKeyExpandedFound) ?? true;
    isExpandedResults = prefs.getBool(prefKeyExpandedResults) ?? true;
    applyDictionary = prefs.getBool(prefKeyApplyDictionary) ?? false;
  }

  /// Saves the application settings to the device's SharedPreferences.
  /// This method writes the current values of various settings, such as
  /// whether certain UI elements should be expanded, and whether the
  /// dictionary should be applied, to the device's SharedPreferences.
  Future<void> save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    await prefs.setBool(prefKeyExpandedSource, isExpandedSource);
    await prefs.setBool(prefKeyExpandedFound, isExpandedArtifactFound);
    await prefs.setBool(prefKeyExpandedResults, isExpandedResults);
    await prefs.setBool(prefKeyApplyDictionary, applyDictionary);
  }
}
