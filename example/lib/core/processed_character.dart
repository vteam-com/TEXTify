import 'package:textify/artifact.dart';

/// Represents a character that has been processed through OCR.
///
/// Contains the original character, associated artifacts, and processing information.
class ProcessedCharacter {
  ProcessedCharacter(this.character);
  String character = '';
  List<Artifact> artifacts = [];
  List<String> description = [];
  List<String> problems = [];
}
