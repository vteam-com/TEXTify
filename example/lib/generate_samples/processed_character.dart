import 'package:textify/artifact.dart';

class ProcessedCharacter {
  ProcessedCharacter(this.character);
  String character = '';
  List<Artifact> artifacts = [];
  List<String> description = [];
  List<String> problems = [];
}
