import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_analysis.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/artifact_region.dart';
import 'package:textify/artifact_serialize.dart';
import 'package:textify/character_definitions.dart';
import 'package:textify/models/score_match.dart';
import 'package:textify/textify.dart';
import 'package:textify_dashboard/widgets/paint_grid.dart';
import 'package:textify_dashboard/widgets/ui_constants.dart';

const double _edgeInsetsAllValue = 4;
const double _displayMatrixPixelSize = 4;
const int _lengthLimit = 2;
const int _count = 20;
const double _containerHeight = 100;
const double _containerWidth = 250;
const double _buildHeaderEdgeInsetsAllValue = 4.0;
const double _textStyleFontSize = 14;
const int _colorFromARGBA = 255;
const int _colorFromARGBR = 169;
const int _colorFromARGBG = 61;
const int _colorFromARGBB = 2;
const int _scoreFactor = 100;
const int _buildTemplatesValue = 2;
const int _buildTemplatesValue2 = 3;

/// Edit screen widget.
///
/// Allows users to edit character definitions and artifact information.
class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.textify,
    required this.artifact,
    required this.characterExpected,
    required this.characterFound,
  });
  final Artifact artifact;
  final String characterExpected;
  final String characterFound;
  final Textify textify;
  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: Center(child: SingleChildScrollView(child: _buildContent())),
    );
  }

  /// Gets the attribute of a character definition for display.
  ///
  /// This method retrieves a specific attribute from a character definition,
  /// used in the editing interface to show relevant information about
  /// character definitions.
  ///
  /// Parameters:
  ///   - `title`: The title prefix for the attribute display.
  ///   - `template`: The character definition template to retrieve attributes from.
  ///
  /// Returns:
  ///   A string representation of the requested attribute.
  String attributeOfCharacterDefinition(
    String title,
    CharacterDefinition template,
  ) {
    return '$title\n40x60 E:${template.enclosures} '
        '${captionWithYesNo("VL", template.lineLeft)} ${captionWithYesNo("VR", template.lineRight)} ${captionWithYesNo("P", template.isPunctuation)}';
  }

  /// Gets the attribute of a matrix for display.
  ///
  /// This method retrieves specific attributes from a matrix artifact,
  /// used in the editing interface to show relevant information about
  /// matrix artifacts.
  ///
  /// Parameters:
  ///   - `title`: The title prefix for the attribute display.
  ///   - `matrix`: The artifact matrix to retrieve attributes from.
  ///
  /// Returns:
  ///   A string representation of the requested matrix attributes.
  String attributeOfMatrix(String title, Artifact matrix) {
    return '$title\n${matrix.cols}x${matrix.rows} E:${widget.artifact.enclosures} '
        '${captionWithYesNo("VL", matrix.verticalLineLeft)} ${captionWithYesNo("VR", matrix.verticalLineRight)} ${captionWithYesNo("P", matrix.isPunctuation())}';
  }

  /// Creates a caption with "Yes" or "No" based on a boolean value.
  ///
  /// This helper method formats a boolean value into a concise "Y/N" format
  /// for display in the editing interface.
  ///
  /// Parameters:
  ///   - `caption`: The caption prefix to display before the Y/N indicator.
  ///   - `value`: The boolean value to convert to "Y" or "N".
  ///
  /// Returns:
  ///   A formatted string showing the caption and Y/N indicator.
  String captionWithYesNo(String caption, bool value) {
    return '$caption:${value ? 'Y' : 'N'}';
  }

  /// Builds the artifact grid widget for displaying character matrices.
  ///
  /// This method creates a container with a header and display matrix showing
  /// artifact information, including original and normalized versions.
  ///
  /// Parameters:
  ///   - [title]: The title to display in the header.
  ///   - [headerBackgroundColor]: The background color for the header.
  ///   - [matrix1]: The primary artifact matrix to display.
  ///   - [matrix2]: The secondary artifact matrix (optional).
  ///   - [textForClipboard]: Text to copy to clipboard when the copy button is pressed.
  static Widget _buildArtifactGrid(
    String title,
    Color headerBackgroundColor,
    Artifact matrix1,
    Artifact? matrix2,
    textForClipboard,
  ) {
    return Container(
      margin: EdgeInsets.all(_edgeInsetsAllValue),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(kBorderRadius),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildHeader(
            title,
            headerBackgroundColor,
            IconButton(
              icon: Icon(Icons.copy),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: textForClipboard));
              },
            ),
          ),
          DisplayMatrix(
            matrix1: matrix1,
            matrix2: matrix2,
            pixelSize: _displayMatrixPixelSize,
          ),
        ],
      ),
    );
  }

  /// Builds the content of the edit screen.
  ///
  /// This method constructs the main content of the edit screen, including
  /// artifact information display, normalized matrices, and matching scores.
  /// It organizes all UI elements in a scrollable layout for easy navigation.
  ///
  /// Returns:
  ///   A widget containing the complete content of the edit screen.
  Widget _buildContent() {
    // Copy: the library returns its cached, unmodifiable score list, and the
    // expected character is reordered below for display.
    final List<ScoreMatch> scoreMatches = List<ScoreMatch>.of(
      widget.textify.getMatchingScoresOfNormalizedMatrix(widget.artifact),
    );

    final ScoreMatch scoreOfExpectedCharacter = scoreMatches.firstWhere(
      (scoreMatch) => scoreMatch.character == widget.characterExpected,
      orElse: () => ScoreMatch(),
    );

    if (scoreOfExpectedCharacter.score == 0) {
      // not found
    } else {
      if (scoreMatches.first != scoreOfExpectedCharacter) {
        // We do not have the expected match
        // Move the expected match to the second position of the list
        scoreMatches.remove(scoreOfExpectedCharacter);
        scoreMatches.insert(1, scoreOfExpectedCharacter);
      }
    }
    // Make sure that we don't have redundant trailing entries
    final scoresMatchToDisplay = scoreMatches
        .fold<List<ScoreMatch>>([], (uniqueList, entry) {
          if (uniqueList.length < _lengthLimit ||
              !uniqueList.any((e) => e.character == entry.character)) {
            uniqueList.add(entry);
          }
          return uniqueList;
        })
        .take(_count)
        .toList();

    final int w = widget.textify.templateWidth;
    final int h = widget.textify.templateHeight;

    final normalized = widget.artifact.createNormalizeMatrix(w, h);

    List<Widget> widgets = [
      // Artifact Original
      _buildArtifactGrid(
        attributeOfMatrix('Artifact\nFound', widget.artifact),
        Colors.black,
        widget.artifact,
        null,
        widget.artifact.toText(forCode: true),
      ),

      // Artifact Adjusted
      _buildArtifactGrid(
        attributeOfMatrix('Artifact\nNormalized', normalized),
        Colors.grey.withAlpha(kTranslucentAlpha),
        normalized,
        null,
        normalized.gridToString(forCode: true),
      ),

      // Expected templates and matches
      ..._buildTemplates(
        scoresMatchToDisplay,
        // Artifact found
        normalized,

        // Expected Character
        widget.characterExpected,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: widgets,
      ),
    );
  }

  /// Builds the header for artifact display.
  ///
  /// This method creates a header widget with title and copy button for artifact
  /// display sections. The header provides context about the displayed artifact
  /// and allows users to easily copy the artifact information to clipboard.
  ///
  /// Parameters:
  ///   - [title]: The title text to display in the header.
  ///   - [headerBackgroundColor]: The background color for the header.
  ///   - [copyButton]: The copy button widget that enables copying to clipboard.
  ///
  /// Returns:
  ///   A widget representing the artifact header with title and copy functionality.
  static Widget _buildHeader(
    String title,
    Color headerBackgroundColor,
    Widget copyButton,
  ) {
    return Container(
      height: _containerHeight,
      width: _containerWidth,
      color: headerBackgroundColor,
      padding: const EdgeInsets.all(_buildHeaderEdgeInsetsAllValue),
      margin: const EdgeInsets.all(_buildHeaderEdgeInsetsAllValue),
      child: Stack(
        alignment: AlignmentDirectional.topStart,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: _textStyleFontSize,
              fontFamily: 'Courier',
            ),
          ),
          Positioned(bottom: 0, right: 0, child: copyButton),
        ],
      ),
    );
  }

  /// Builds the templates section for character matching.
  ///
  /// This method constructs the template display section showing matching scores
  /// and character definitions. It includes expected matches, variations, and
  /// detailed artifact information for each matching character.
  ///
  /// Parameters:
  ///   - [scoreMatches]: List of score matches to display.
  ///   - [matrixNormalized]: The normalized matrix artifact to display.
  ///   - [characterExpected]: The expected character being matched.
  ///
  /// Returns:
  ///   A list of widgets representing the template section with matching information.
  List<Widget> _buildTemplates(
    List<ScoreMatch> scoreMatches,
    Artifact matrixNormalized,
    // Expected
    String characterExpected,
  ) {
    List<Widget> widgets = [];

    int index = 0;

    for (final ScoreMatch match in scoreMatches) {
      if (match.score > 0) {
        String title = 'Match ${++index}';
        Color headerColor = index == 1
            ? const Color.fromARGB(
                _colorFromARGBA,
                _colorFromARGBR,
                _colorFromARGBG,
                _colorFromARGBB,
              )
            : Colors.red.withAlpha(kTranslucentAlpha);
        if (match.character == characterExpected) {
          title += ' EXPECTED';
          headerColor = Colors.green.withAlpha(kTranslucentAlpha);
        }

        final CharacterDefinition? definition = Textify.characterDefinitions
            .getDefinition(match.character);
        if (definition != null) {
          final templateMatrix = definition.matrices[match.matrixIndex];

          title +=
              '\n"${match.character}" [${templateMatrix.font}]\nScore ${(match.score * _scoreFactor).toStringAsFixed(1)}% ${attributeOfCharacterDefinition('', definition)}';
        }

        final Artifact characterMatrix = Textify.characterDefinitions.getMatrix(
          match.character,
          match.matrixIndex,
        );

        widgets.add(
          Column(
            children: [
              _buildArtifactGrid(
                title,
                headerColor,
                matrixNormalized,
                characterMatrix,
                characterMatrix..gridToString(forCode: true),
              ),
              ..._buildVariations(
                match.character,
                matrixNormalized,
                [
                  0,
                  1,
                  _buildTemplatesValue,
                  _buildTemplatesValue2,
                ].where((number) => number != match.matrixIndex).toList(),
              ),
            ],
          ),
        );
      }
    }
    return widgets;
  }

  /// Builds a single variation of a character template.
  ///
  /// This method creates a widget displaying a specific variation of a character
  /// template including the character, font information, and matching score.
  /// It shows how well the found artifact matches this particular template variation.
  ///
  /// Parameters:
  ///   - [character]: The character being displayed.
  ///   - [matrixFound]: The artifact matrix that was found.
  ///   - [matrixIndex]: The index of the template matrix to display.
  ///
  /// Returns:
  ///   A widget representing a single variation of the character template
  ///   or null if no valid variation exists for the given parameters.
  Widget? _buildVariation(
    String character,
    Artifact matrixFound,
    int matrixIndex,
  ) {
    final CharacterDefinition? definition = Textify.characterDefinitions
        .getDefinition(character);
    if (definition != null && matrixIndex < definition.matrices.length) {
      final templatedMatrix = definition.matrices[matrixIndex];

      final double scoreForThisVariation =
          Artifact.hammingDistancePercentageOfTwoArtifacts(
            matrixFound,
            templatedMatrix,
          ) *
          100;

      final Artifact characterMatrix = Textify.characterDefinitions.getMatrix(
        character,
        matrixIndex,
      );

      return _buildArtifactGrid(
        '"$character" [${templatedMatrix.font}]\nScore ${scoreForThisVariation.toStringAsFixed(kScoreFractionDigits)}%',
        Colors.grey.shade900,
        matrixFound,
        characterMatrix,
        characterMatrix..gridToString(forCode: true),
      );
    }
    return null;
  }

  /// Builds multiple variations of character templates.
  ///
  /// This method creates a list of widgets displaying various template variations
  /// for a given character. It shows different matrix indices that can represent
  /// the same character with different styling or orientation.
  ///
  /// Parameters:
  ///   - [character]: The character whose variations are to be displayed.
  ///   - [matrixFound]: The artifact matrix that was found.
  ///   - [matrixIndexes]: List of matrix index numbers to display as variations.
  ///
  /// Returns:
  ///   A list of widgets representing the different variations of the character template.
  List<Widget> _buildVariations(
    String character,
    Artifact matrixFound,
    List<int> matrixIndexes,
  ) {
    List<Widget> widgets = [];
    for (final matrixIndex in matrixIndexes) {
      final variation = _buildVariation(character, matrixFound, matrixIndex);
      if (variation != null) {
        widgets.add(variation);
      }
    }
    return widgets;
  }
}
