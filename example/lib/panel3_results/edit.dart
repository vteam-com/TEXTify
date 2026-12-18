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

const double _edgeInsetsAllValue = 4;
const double _borderRadiusCircularRadius = 8.0;
const double _displayMatrixPixelSize = 4;
const int _lengthLimit = 2;
const int _count = 20;
const int _withAlphaA = 100;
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
const int _toStringAsFixedFractionDigits = 2;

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
      body: Center(child: SingleChildScrollView(child: _buildContent(context))),
    );
  }

  String attributeOfCharacterDefinition(
    String title,
    CharacterDefinition template,
  ) {
    return '$title\n40x60 E:${template.enclosures} '
        '${captionWithYesNo("VL", template.lineLeft)} ${captionWithYesNo("VR", template.lineRight)} ${captionWithYesNo("P", template.isPunctuation)}';
  }

  String attributeOfMatrix(String title, Artifact matrix) {
    return '$title\n${matrix.cols}x${matrix.rows} E:${widget.artifact.enclosures} '
        '${captionWithYesNo("VL", matrix.verticalLineLeft)} ${captionWithYesNo("VR", matrix.verticalLineRight)} ${captionWithYesNo("P", matrix.isPunctuation())}';
  }

  String captionWithYesNo(String caption, bool value) {
    return '$caption:${value ? 'Y' : 'N'}';
  }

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
        borderRadius: BorderRadius.circular(_borderRadiusCircularRadius),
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

  Widget _buildContent(BuildContext context) {
    final List<ScoreMatch> scoreMatches = widget.textify
        .getMatchingScoresOfNormalizedMatrix(widget.artifact);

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
        Colors.grey.withAlpha(_withAlphaA),
        normalized,
        null,
        normalized.gridToString(forCode: true),
      ),

      // Expected templates and matches
      ..._buildTemplates(
        scoresMatchToDisplay,
        w,
        h,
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

  List<Widget> _buildTemplates(
    List<ScoreMatch> scoreMatches,
    int w,
    int h,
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
            : Colors.red.withAlpha(_withAlphaA);
        if (match.character == characterExpected) {
          title += ' EXPECTED';
          headerColor = Colors.green.withAlpha(_withAlphaA);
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
        '"$character" [${templatedMatrix.font}]\nScore ${scoreForThisVariation.toStringAsFixed(_toStringAsFixedFractionDigits)}%',
        Colors.grey.shade900,
        matrixFound,
        characterMatrix,
        characterMatrix..gridToString(forCode: true),
      );
    }
    return null;
  }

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
