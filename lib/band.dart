/// This library is part of the Textify package.
/// Provides Band implementation for organizing and processing Artifacts in horizontal strips.
library;

import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:textify/artifact.dart';
import 'package:textify/artifact_grid_transform.dart';
import 'package:textify/artifact_region.dart';
import 'package:textify/artifact_splitting.dart' as splitting;
import 'package:textify/band_baseline.dart';
import 'package:textify/image_helpers.dart';

export 'package:textify/artifact.dart';

/// Represents a horizontal band (aka strip) in an image/document.
///
/// A Band contains multiple [Artifact] objects and provides methods for
/// analyzing their layout and characteristics.
class Band {
  static const int _uninitializedStat = -1;
  static const int _defaultKerningWidth = 4;

  static const int _minArtifactsForStats = 2;
  static const int _minArtifactsForSpaceDetection = 2;
  static const int _pairArtifactsCount = 2;

  static const double _minWideSplitRatio = 1.5;
  static const double _attachmentMaxAreaRatio = 0.25;
  static const double _attachmentMaxDistanceRatio = 0.25;
  static const double _attachmentMaxLineHeightRatio = 0.6;
  static const double _attachmentMaxLineWidthRatio = 0.8;
  static const double _minLineArtifactHeightRatio = 0.6;

  static const int _spaceBorderWidth = 2;
  static const int _minSpaceWidth = 2;
  static const double _spaceMedianMultiplier = 1.6;
  static const double _spaceMinWidthRatio = 0.3;
  static const double _spaceGapJumpRatio = 1.8;

  // Without a clear jump in a line's gaps, a percentile threshold can cut
  // through the letter gaps themselves: glyphs with straight sides (`H I`)
  // sit wider apart than round or slanted ones. A word space adds a whole
  // space glyph to the letter gap, so it stands at least half again as wide
  // as the widest gap between letters.
  static const double _minWordToLetterGapRatio = 1.5;

  // A word space is a third of an em or wider and capitals stand about two
  // thirds of an em: the narrowest word gap is about a third of the tallest
  // glyph. Small text lowers the minimum below the columns that were always
  // required; nothing raises it.
  static const int _glyphHeightPerWordGap = 3;
  static const int _maxMinimumWordGap =
      _spaceBorderWidth * _pairArtifactsCount + _minSpaceWidth;
  static const int _gapMidpointDivisor = 2;
  static const double _maxJumpThresholdWidthRatio = 2.0;
  static const int _minGapsForJumpCap = 4;
  static const int _maxIntValue = 0x7FFFFFFF;
  static const int _maxDistanceSentinel = 1 << 30;
  static const double _tightGapMinVerticalOverlapRatio = 0.75;

  // Space quality validation: if more than this fraction of words have
  // ≤ _maxShortWordLength artifacts, the threshold was too low.
  static const double _maxShortWordRatio = 0.4;
  static const int _maxShortWordLength = 2;
  static const int _minWordsForSpaceValidation = 3;
  static const double _tightGapMaxMergedWidthRatio = 1.2;
  static const double _tightGapSmallToLargeAreaRatio = 0.45;

  static const double _mergeOverlapThreshold = 0.8;

  /// Creates a new Band instance.
  ///
  /// Initializes an empty band with no artifacts.
  Band();

  /// Creates a Band from an artifact region matrix.
  ///
  /// This factory method analyzes a region matrix to find sub-artifacts,
  /// positions them correctly using the provided offset, and creates a new Band
  /// containing these artifacts.
  ///
  /// Parameters:
  ///   [regionMatrix]: The artifact matrix representing a region to analyze.
  ///   [offset]: The position offset to apply to found artifacts.
  ///
  /// Returns:
  ///   A new Band containing the properly positioned and processed artifacts.
  factory Band.splitArtifactIntoBand({
    required final Artifact regionMatrix,
    required final IntOffset offset,
  }) {
    //
    // Find the Matrices in the Region
    //
    List<Artifact> artifactsFound = regionMatrix.findSubArtifacts();

    //
    // IntOffset their locations found
    //
    Artifact.offsetArtifacts(
      artifactsFound,
      offset.x.toInt(),
      offset.y.toInt(),
    );

    //
    // Band
    //
    final Band newBand = Band();

    // sort horizontally
    artifactsFound.sort(
      (a, b) => a.locationFound.x.compareTo(b.locationFound.x),
    );

    newBand.mergeDiscardableArtifactsIntoNeighbors(artifactsFound);

    int totalHeight = 0;
    for (final Artifact artifact in artifactsFound) {
      totalHeight += artifact.rectFound.height;
    }
    final int avgHeight = artifactsFound.isEmpty
        ? 0
        : (totalHeight / artifactsFound.length).round();
    final int minLineHeight = (avgHeight * _minLineArtifactHeightRatio).round();

    for (final Artifact artifact in artifactsFound) {
      final bool discardable = artifact.discardableContent();
      if (discardable && !_shouldKeepLineArtifact(artifact, minLineHeight)) {
        continue;
      }
      newBand.addArtifact(artifact);
    }

    // All artifacts will have the same grid height.
    newBand.padVerticallyArtifactToMatchTheBand();

    // Merge overlapping inner strokes (e.g., disconnected diagonals in 'X').
    newBand.mergeArtifactsBasedOnVerticalAlignment();
    // Repair small intra-glyph gaps caused by binarization (e.g., serif diagonals).
    newBand.mergeArtifactsWithTightGaps();

    newBand.clearStats();

    return newBand;
  }

  /// List of artifacts contained within this band.
  List<Artifact> artifacts = [];

  /// Retrieves the concatenated text from all artifacts in the band.
  ///
  /// Iterates through all artifacts in the band and combines their matched
  /// characters into a single string.
  ///
  /// Returns:
  /// A string containing all the text from the artifacts in this band.
  String getText() {
    String text = '';

    for (final Artifact a in artifacts) {
      text += a.matchingCharacter;
    }
    return text;
  }

  /// The narrowest gap read as a word space when spaces were detected in this
  /// band; 0 until then.
  int wordGapThreshold = 0;

  /// Private fields to store calculated average of space between each artifacts
  int _averageKerning = _uninitializedStat;

  /// Private fields to store calculated average of artifact width
  int _averageWidth = _uninitializedStat;

  /// Gets the average kerning between adjacent artifacts in the band.
  ///
  /// Triggers calculation if not previously computed.
  ///
  /// Returns:
  /// The average kerning as a double, or -1 if there are fewer than 2 artifacts.
  int get averageKerning {
    if ((_averageKerning == _uninitializedStat ||
        _averageWidth == _uninitializedStat)) {
      updateStatistics();
    }
    return _averageKerning;
  }

  /// Kerning between each artifact when applying packing
  final int kerningWidth = _defaultKerningWidth;

  /// Gets the average width of artifacts in the band.
  ///
  /// Triggers calculation if not previously computed.
  ///
  /// Returns:
  /// The average width as a double, or -1 if there are fewer than 2 artifacts.
  int get averageWidth {
    if ((_averageKerning == _uninitializedStat ||
        _averageWidth == _uninitializedStat)) {
      updateStatistics();
    }
    return _averageWidth;
  }

  /// Removes all empty artifacts from the band's artifact list.
  ///
  /// An empty artifact is determined by the [Artifact.isEmpty] property.
  /// This method modifies the artifacts list in-place, filtering out any artifacts
  /// that are considered empty.
  void removeEmptyArtifacts() {
    artifacts.removeWhere((artifact) => artifact.isEmpty);
  }

  /// Resets the cached statistics for kerning and width.
  ///
  /// This method sets the average kerning and average width to their default
  /// uninitialized state, forcing recalculation when next accessed.
  void clearStats() {
    _averageKerning = _uninitializedStat;
    _averageWidth = _uninitializedStat;
  }

  /// Calculates the average Kerning between adjacent artifacts and their average width.
  ///
  /// This method computes the mean horizontal distance between the right edge of
  /// one artifact and the left edge of the next artifact in the list. It also
  /// calculates the average width of all artifacts. The artifacts are assumed
  /// to be sorted from left to right.
  ///
  /// If there are fewer than 2 artifacts, both averages are set to -1.
  void updateStatistics() {
    if (artifacts.length < _minArtifactsForStats) {
      _averageKerning = _uninitializedStat;
      _averageWidth = rectangleAdjusted.width;
      return;
    }

    double totalWidth = 0;
    double totalKerning = 0;
    int count = artifacts.length;

    for (int i = 1; i < artifacts.length; i++) {
      final artifact = artifacts[i];
      totalWidth += artifact.rectAdjusted.width;

      final int kerning =
          artifact.rectAdjusted.left - artifacts[i - 1].rectAdjusted.right;
      totalKerning += kerning;
    }
    _averageWidth = (totalWidth / count).round();
    _averageKerning = (totalKerning / count).round();
  }

  /// Adds the given artifact to the band.
  ///
  /// This method adds the provided [artifact] to the list of artifacts in the band.
  /// It also resets the cached rectangle, as the addition or removal of an artifact
  /// can affect the overall layout and dimensions of the band.
  void addArtifact(final Artifact artifact) {
    // reset the cached rectangle each time an artifact is added or removed
    artifacts.add(artifact);
    clearStats();
  }

  /// Adds all the given artifacts to the band.
  ///
  /// This method adds the provided [artifacts] to the existing list of artifacts in the band.
  /// It also resets the cached rectangle, as the addition or removal of an artifact
  /// can affect the overall layout and dimensions of the band.
  void addArtifacts(final List<Artifact> artifacts) {
    this.artifacts.addAll(artifacts);
  }

  /// Sorts the artifacts in this band from left to right.
  ///
  /// This method orders the artifacts based on their left edge position,
  /// ensuring they are in the correct sequence as they appear in the band.
  void sortArtifactsLeftToRight() {
    artifacts.sort(
      (a, b) => a.rectAdjusted.left.compareTo(b.rectAdjusted.left),
    );
  }

  /// Splits an artifact into multiple artifacts based on detected valleys.
  ///
  /// This method analyzes the given artifact to find natural splitting points
  /// (valleys in the pixel density) and divides it into multiple artifacts.
  ///
  /// [artifactToSplit] The artifact to be split into multiple components.
  /// Returns a list of new artifacts created from the split.
  List<Artifact> splitChunk(Artifact artifactToSplit) {
    final bool allowSoftValleys =
        artifactToSplit.cols >= (averageWidth * _minWideSplitRatio).round();
    // Get columns where to split the artifact
    List<int> splitColumns = splitting.artifactValleysOffsets(
      artifactToSplit,
      allowSoftValleys: allowSoftValleys,
    );

    // If no split columns found, return empty list
    if (splitColumns.isEmpty) {
      return [];
    }

    List<Artifact> artifactsFromColumns = splitting.splitArtifactByColumns(
      artifactToSplit,
      splitColumns,
    );

    return artifactsFromColumns;
  }

  /// Merges connected artifacts based on specified thresholds.
  ///
  /// This method iterates through the list of artifacts and merges those that are
  /// considered connected based on vertical and horizontal thresholds.
  ///
  /// The algorithm works by:
  /// 1. Sorting artifacts by their horizontal position
  /// 2. Creating a working copy of the sorted artifacts
  /// 3. For each artifact, checking if it should be merged with any subsequent artifacts
  /// 4. If artifacts should be merged, combining them and removing the merged artifact
  ///
  /// After processing, the band's artifacts list is replaced with the merged artifacts.
  void mergeArtifactsBasedOnVerticalAlignment() {
    final List<Artifact> mergedArtifacts = [];

    // First, sort artifacts by their horizontal position
    final List<Artifact> sortedArtifacts = List.from(artifacts);
    sortedArtifacts.sort(
      (a, b) => a.rectFound.left.compareTo(b.rectFound.left),
    );

    // Create a working copy of the artifacts list
    final List<Artifact> workingArtifacts = List.from(sortedArtifacts);

    for (int i = 0; i < workingArtifacts.length; i++) {
      final Artifact current = workingArtifacts[i];

      for (int j = i + 1; j < workingArtifacts.length; j++) {
        final Artifact next = workingArtifacts[j];

        // Check if these artifacts should be merged
        if (shouldMergeArtifacts(current, next)) {
          // current.debugPrintGrid();
          // next.debugPrintGrid();

          current.mergeArtifact(next);
          workingArtifacts.removeAt(j);
          j--; // Adjust index since we removed an artifact
        }
      }

      mergedArtifacts.add(current);
    }

    artifacts = mergedArtifacts;
  }

  /// Merges adjacent artifacts that are separated by very small gaps but overlap
  /// strongly in the vertical axis. This helps repair split glyphs (e.g., serif
  /// diagonals) without merging full adjacent letters.
  void mergeArtifactsWithTightGaps() {
    if (artifacts.length < _minArtifactsForStats) {
      return;
    }

    sortArtifactsLeftToRight();
    updateStatistics();

    if (averageWidth <= 0) {
      return;
    }

    final int baseKerning = averageKerning > 0 ? averageKerning : kerningWidth;
    final int minGap = max(1, _minSpaceWidth - 1);
    final int tightGapThreshold = max(
      minGap,
      min(baseKerning, kerningWidth) ~/ _pairArtifactsCount,
    );

    int i = 0;
    while (i < artifacts.length - 1) {
      final Artifact left = artifacts[i];
      final Artifact right = artifacts[i + 1];

      final int gap = right.rectFound.left - left.rectFound.right;
      if (gap >= 0 && gap <= tightGapThreshold) {
        final IntRect overlap = left.rectFound.intersect(right.rectFound);
        final int overlapHeight = overlap.isEmpty ? 0 : overlap.height;
        final int minHeight = min(
          left.rectFound.height,
          right.rectFound.height,
        );
        final double verticalOverlapRatio = minHeight <= 0
            ? 0
            : overlapHeight / minHeight;

        final int leftArea = left.rectFound.width * left.rectFound.height;
        final int rightArea = right.rectFound.width * right.rectFound.height;
        final int smallerArea = min(leftArea, rightArea);
        final int largerArea = max(leftArea, rightArea);
        final double areaRatio = largerArea <= 0 ? 0 : smallerArea / largerArea;

        final int mergedWidth = right.rectFound.right - left.rectFound.left;
        final bool widthAcceptable =
            mergedWidth <= (averageWidth * _tightGapMaxMergedWidthRatio);
        final bool tinyAttachment =
            areaRatio <= _tightGapSmallToLargeAreaRatio ||
            left.discardableContent() ||
            right.discardableContent();

        if (verticalOverlapRatio >= _tightGapMinVerticalOverlapRatio &&
            widthAcceptable &&
            tinyAttachment) {
          left.mergeArtifact(right);
          artifacts.removeAt(i + 1);
          continue;
        }
      }
      i++;
    }

    clearStats();
  }

  /// Merges discardable artifacts (tiny or line-like) into nearby neighbors
  /// when they are within a small, size-relative distance. This recovers
  /// detached strokes (e.g., diagonals in serif letters) without hardcoding
  /// specific words.
  void mergeDiscardableArtifactsIntoNeighbors(List<Artifact> artifactsFound) {
    final List<Artifact> keep = [];
    final List<Artifact> discardable = [];

    for (final Artifact artifact in artifactsFound) {
      if (artifact.discardableContent()) {
        discardable.add(artifact);
      } else {
        keep.add(artifact);
      }
    }

    if (keep.isEmpty || discardable.isEmpty) {
      return;
    }

    final int avgWidth = _averageRectDimension(keep, (rect) => rect.width);
    final int avgHeight = _averageRectDimension(keep, (rect) => rect.height);

    final int maxDistance = max(
      1,
      (min(avgWidth, avgHeight) * _attachmentMaxDistanceRatio).round(),
    );

    for (final Artifact tiny in discardable) {
      Artifact? best;
      int bestDistance = _maxDistanceSentinel;

      for (final Artifact big in keep) {
        if (!_isEligibleAttachment(
          tiny,
          big,
          maxDistance,
          avgWidth,
          avgHeight,
        )) {
          continue;
        }

        final int distance = _rectDistance(tiny.rectFound, big.rectFound);
        if (distance < bestDistance) {
          bestDistance = distance;
          best = big;
        }
      }

      if (best != null) {
        best.mergeArtifact(tiny);
      }
    }
  }

  /// Returns the rounded average of a selected rectangle dimension.
  static int _averageRectDimension(
    List<Artifact> artifacts,
    int Function(IntRect) selector,
  ) {
    int total = 0;
    for (final Artifact artifact in artifacts) {
      total += selector(artifact.rectFound);
    }
    return (total / artifacts.length).round();
  }

  /// Computes the edge-to-edge distance between two rectangles.
  static int _rectDistance(IntRect a, IntRect b) {
    int dx = 0;
    if (a.right < b.left) {
      dx = b.left - a.right;
    } else if (b.right < a.left) {
      dx = a.left - b.right;
    }

    int dy = 0;
    if (a.bottom < b.top) {
      dy = b.top - a.bottom;
    } else if (b.bottom < a.top) {
      dy = a.top - b.bottom;
    }

    return max(dx, dy);
  }

  /// Checks whether a tiny artifact can be merged into a nearby neighbor.
  static bool _isEligibleAttachment(
    Artifact tiny,
    Artifact big,
    int maxDistance,
    int avgWidth,
    int avgHeight,
  ) {
    final IntRect tinyRect = tiny.getContentRect();
    final IntRect bigRect = big.getContentRect();

    if (tinyRect.isEmpty || bigRect.isEmpty) {
      return false;
    }

    final int tinyArea = tinyRect.width * tinyRect.height;
    final int bigArea = bigRect.width * bigRect.height;

    if (tinyArea > (bigArea * _attachmentMaxAreaRatio)) {
      return false;
    }

    if (tiny.isConsideredLine()) {
      if (tinyRect.height >= (avgHeight * _attachmentMaxLineHeightRatio)) {
        return false;
      }
      if (tinyRect.width >= (avgWidth * _attachmentMaxLineWidthRatio)) {
        return false;
      }
    }

    return _withinExpandedRect(tiny.rectFound, big.rectFound, maxDistance);
  }

  static bool _withinExpandedRect(IntRect inner, IntRect outer, int padding) {
    return inner.left >= (outer.left - padding) &&
        inner.right <= (outer.right + padding) &&
        inner.top >= (outer.top - padding) &&
        inner.bottom <= (outer.bottom + padding);
  }

  /// Keeps tall line artifacts that are likely part of a real character.
  static bool _shouldKeepLineArtifact(Artifact artifact, int minLineHeight) {
    if (!artifact.isConsideredLine()) {
      return false;
    }
    return artifact.rectFound.height >= minLineHeight;
  }

  /// Determines if two artifacts should be merged based on their spatial relationship.
  ///
  /// This method checks if the smaller artifact significantly overlaps with the larger one.
  /// If the smaller artifact has at least 80% overlap with the larger one, they are
  /// considered parts of the same character and should be merged.
  ///
  /// Parameters:
  ///   [artifact1]: The first artifact to check.
  ///   [artifact2]: The second artifact to check.
  ///
  /// Returns:
  ///   true if the artifacts should be merged, false otherwise.
  bool shouldMergeArtifacts(
    final Artifact artifact1,
    final Artifact artifact2,
  ) {
    // Calculate areas to determine which is smaller
    final int area1 = artifact1.rectFound.width * artifact1.rectFound.height;
    final int area2 = artifact2.rectFound.width * artifact2.rectFound.height;

    // Identify smaller and larger artifacts
    final Artifact smaller = area1 <= area2 ? artifact1 : artifact2;
    final Artifact larger = area1 <= area2 ? artifact2 : artifact1;

    // Calculate overlap area
    final IntRect overlap = smaller.rectFound.intersect(larger.rectFound);
    if (overlap.isEmpty) {
      return false;
    }

    final int overlapArea = overlap.width * overlap.height;
    final int smallerArea = smaller.rectFound.width * smaller.rectFound.height;

    // If the smaller artifact overlaps with the larger one by at least 80%,
    // they should be merged
    return overlapArea >= (smallerArea * _mergeOverlapThreshold);
  }

  /// Replaces a single artifact with multiple artifacts in the band.
  ///
  /// This method removes the specified artifact from the band's artifact list
  /// and inserts the provided list of artifacts at the same position.
  /// It also clears cached statistics since the band's composition has changed.
  ///
  /// Parameters:
  ///   [artifactToReplace]: The artifact to be removed from the band.
  ///   [artifactsToInsert]: The list of artifacts to insert in its place.
  void replaceOneArtifactWithMore(
    final Artifact artifactToReplace,
    final List<Artifact> artifactsToInsert,
  ) {
    int index = artifacts.indexOf(artifactToReplace);
    artifacts.removeAt(index);
    artifacts.insertAll(index, artifactsToInsert);
    clearStats();
  }

  /// Identifies and inserts space artifacts between existing artifacts in the band.
  ///
  /// This method analyzes the Kerning between artifacts and inserts space artifacts
  /// where the Kerning exceeds a certain threshold.
  ///
  /// The process involves:
  /// 1. Calculating a threshold Kerning size based on the average width.
  /// 2. Iterating through artifacts to identify Kerning exceeding the threshold.
  /// 3. Creating a list of artifacts that need spaces inserted before them.
  /// 4. Inserting space artifacts at the appropriate positions.
  ///
  /// The threshold is derived from the median gap between artifacts.
  void identifySpacesInBand() {
    updateStatistics();

    if (artifacts.length < _minArtifactsForSpaceDetection) {
      return;
    }

    final List<int> gaps = [];
    for (int i = 1; i < artifacts.length; i++) {
      final int leftEdge = artifacts[i - 1].rectFound.right;
      final int rightEdge = artifacts[i].rectFound.left;
      final int gap = rightEdge - leftEdge;
      if (gap > 0) {
        gaps.add(gap);
      }
    }

    final int minimumWordGap = _minimumWordGap();

    // Calculate a threshold based on gap distribution (robust to large spaces)
    final int spaceThreshold = calculateSpaceThreshold(gaps);
    _insertSpacesAboveThreshold(spaceThreshold, minimumWordGap);

    // Validate: if too many short words, the threshold was too low.
    // Retry with a conservative (median-based) threshold.
    if (_hasExcessiveShortWords()) {
      artifacts.removeWhere((a) => a.matchingCharacter == ' ');
      final int conservativeThreshold = _conservativeSpaceThreshold(gaps);
      if (conservativeThreshold > spaceThreshold) {
        _insertSpacesAboveThreshold(conservativeThreshold, minimumWordGap);
      } else {
        // Conservative threshold is not higher — the original was reasonable.
        _insertSpacesAboveThreshold(spaceThreshold, minimumWordGap);
      }
    }
  }

  /// Inserts space artifacts between characters whose gap reaches both
  /// [spaceThreshold] and [minimumWordGap], and records the gap required in
  /// [wordGapThreshold].
  void _insertSpacesAboveThreshold(int spaceThreshold, int minimumWordGap) {
    wordGapThreshold = max(spaceThreshold, minimumWordGap);
    for (int i = 1; i < artifacts.length; i++) {
      final int gap =
          artifacts[i].rectFound.left - artifacts[i - 1].rectFound.right;
      if (gap >= wordGapThreshold) {
        _insertSpaceArtifact(i);
        i++;
      }
    }
  }

  /// Returns the narrowest gap that can be a word space in this band: a
  /// third of its tallest glyph, between [_minSpaceWidth] and
  /// [_maxMinimumWordGap] columns.
  int _minimumWordGap() {
    int tallest = 0;
    for (final Artifact artifact in artifacts) {
      if (artifact.matchingCharacter != ' ') {
        tallest = max(tallest, artifact.getContentRect().height);
      }
    }
    return (tallest / _glyphHeightPerWordGap).ceil().clamp(
      _minSpaceWidth,
      _maxMinimumWordGap,
    );
  }

  /// Returns true if the current spacing produces too many short words,
  /// suggesting the space threshold is too low.
  bool _hasExcessiveShortWords() {
    int totalWords = 0;
    int shortWords = 0;
    int currentWordLength = 0;

    for (final Artifact a in artifacts) {
      if (a.matchingCharacter == ' ') {
        if (currentWordLength > 0) {
          totalWords++;
          if (currentWordLength <= _maxShortWordLength) {
            shortWords++;
          }
        }
        currentWordLength = 0;
      } else {
        currentWordLength++;
      }
    }
    if (currentWordLength > 0) {
      totalWords++;
      if (currentWordLength <= _maxShortWordLength) {
        shortWords++;
      }
    }

    if (totalWords < _minWordsForSpaceValidation) {
      return false;
    }
    return shortWords / totalWords > _maxShortWordRatio;
  }

  /// Returns a more conservative space threshold using the median gap
  /// instead of the 33rd percentile.
  int _conservativeSpaceThreshold(List<int> gaps) {
    // gaps is already sorted by calculateSpaceThreshold
    final int baseGap = gaps[gaps.length ~/ 2];
    final int thresholdFromGaps = (baseGap * _spaceMedianMultiplier).round();
    final int thresholdFromWidth = (averageWidth * _spaceMinWidthRatio).round();
    return max(_minSpaceWidth, max(thresholdFromGaps, thresholdFromWidth));
  }

  /// Calculates an appropriate threshold for determining if a gap should be considered a space
  ///
  /// This method analyzes the distribution of gaps between artifacts to determine
  /// a suitable threshold for identifying spaces.
  ///
  /// Returns:
  /// An integer representing the minimum gap width to be considered a space
  int calculateSpaceThreshold(List<int> gaps) {
    if (gaps.isEmpty) {
      return _minSpaceWidth;
    }

    gaps.sort();

    // Cap the jump threshold at a reasonable multiple of average character width.
    // Multi-scale gap distributions (e.g., monospace text with 1-, 2-, and 6-space
    // gaps) can cause the algorithm to pick the top-end jump, producing an
    // unreasonably high threshold that misses smaller but valid spaces.
    // Only apply the cap when there are enough gaps for the median-based
    // fallback to produce a reliable threshold.
    final int maxReasonable = max(
      _minSpaceWidth,
      (averageWidth * _maxJumpThresholdWidthRatio).round(),
    );
    final int jumpThreshold = tryJumpThreshold(gaps, maxReasonable);
    if (jumpThreshold > 0) {
      final int minFromWidth = (averageWidth * _spaceMinWidthRatio).round();
      return max(_minSpaceWidth, max(jumpThreshold, minFromWidth));
    }

    // If the uncapped best jump is valid but exceeded the cap,
    // and we have very few gaps (cap may be unreliable), accept it.
    if (gaps.length < _minGapsForJumpCap) {
      final int uncapped = tryJumpThreshold(gaps, _maxIntValue);
      if (uncapped > 0) {
        return max(_minSpaceWidth, uncapped);
      }
    }

    // Use lower percentile (~33rd) instead of median to avoid contamination
    // from word-space gaps that inflate the base value in gradual distributions.
    final int baseGap = gaps[gaps.length ~/ 3];
    final int thresholdFromGaps = (baseGap * _spaceMedianMultiplier).round();
    final int thresholdFromWidth = (averageWidth * _spaceMinWidthRatio).round();
    return separatedSpaceThreshold(
      gaps,
      max(_minSpaceWidth, max(thresholdFromGaps, thresholdFromWidth)),
    );
  }

  /// Returns [threshold] when the gaps it reads as word spaces stand apart
  /// from the gaps it leaves between letters, or the next threshold that
  /// does.
  ///
  /// [sortedGaps] are the line's gaps, smallest first. Word gaps stand apart
  /// when the narrowest is at least [_minWordToLetterGapRatio] times the
  /// widest letter gap. When [threshold] cuts a continuum, it moves up to
  /// the midpoint of the next such break; without one, above every gap.
  static int separatedSpaceThreshold(List<int> sortedGaps, int threshold) {
    final int firstWordGap = sortedGaps.indexWhere((gap) => gap >= threshold);
    if (firstWordGap <= 0) {
      // No word gap, or no letter gap to tell them from.
      return threshold;
    }
    for (int i = firstWordGap; i < sortedGaps.length; i++) {
      final int letterGap = sortedGaps[i - 1];
      final int wordGap = sortedGaps[i];
      if (wordGap >= letterGap * _minWordToLetterGapRatio) {
        return i == firstWordGap
            ? threshold
            : ((letterGap + wordGap) / _gapMidpointDivisor).round();
      }
    }
    return sortedGaps.last + 1;
  }

  /// Inserts a space artifact at [index], between the artifacts now at
  /// `index - 1` and [index], filling the blank between them.
  ///
  /// Unlike space detection, this never declines a narrow blank: the caller
  /// has already decided that a space belongs there.
  void insertSpaceAt(final int index) {
    _insertSpaceArtifact(index);
    clearStats();
  }

  /// Inserts the space artifact of [insertSpaceAt], leaving the statistics
  /// as they are: space detection keeps the glyph-only averages.
  void _insertSpaceArtifact(final int index) {
    final IntRect left = artifacts[index - 1].rectFound;
    final IntRect right = artifacts[index].rectFound;
    final int gap = right.left - left.right;
    final int border = gap > _spaceBorderWidth * _pairArtifactsCount
        ? _spaceBorderWidth
        : 0;
    insertArtifactForSpace(
      artifacts: artifacts,
      insertAtIndex: index,
      cols: max(1, gap - (border * _pairArtifactsCount)),
      rows: rectangleOriginal.height,
      locationFoundAt: IntOffset(left.right + border, left.top),
    );
  }

  /// Inserts a space artifact at a specified position in the artifacts list.
  ///
  /// This method creates a new empty Artifact representing a space character and
  /// inserts it into the provided artifacts list at the specified index.
  ///
  /// Parameters:
  ///   [artifacts]: The list of artifacts to insert the space into.
  ///   [insertAtIndex]: The index at which to insert the space artifact.
  ///   [cols]: The width of the space artifact in columns.
  ///   [rows]: The height of the space artifact in rows.
  ///   [locationFoundAt]: The position where the space artifact should be placed.
  ///
  void insertArtifactForSpace({
    required final List<Artifact> artifacts,
    required final int insertAtIndex,
    required final int cols,
    required final int rows,
    required final IntOffset locationFoundAt,
  }) {
    final Artifact artifactSpace = Artifact.fromMatrix(Artifact(cols, rows));
    artifactSpace.matchingCharacter = ' ';
    artifactSpace.locationFound = locationFoundAt;
    artifacts.insert(insertAtIndex, artifactSpace);
  }

  /// Adjusts the positions of artifacts to pack them from left to right.
  ///
  /// This method repositions all artifacts in the band, aligning them
  /// from left to right with proper spacing. It performs the following steps:
  ///
  /// 1. Adds top and bottom padding to each artifact's matrix.
  /// 2. Shifts each artifact horizontally to align with the left edge of the band.
  /// 3. Adjusts the vertical position of each artifact to align with the band's top.
  /// 4. Updates the artifact's rectangle positions.
  /// 5. Increments the left position for the next artifact, including character spacing.
  ///
  /// This method modifies the positions of all artifacts in the band to create
  /// a left-aligned, properly spaced arrangement.
  void packArtifactLeftToRight() {
    int left = rectangleOriginal.left;
    int top = artifacts.first.locationFound.y;

    for (final Artifact artifact in artifacts) {
      artifact.locationAdjusted = IntOffset(left, top);

      left += artifact.rectAdjusted.width;
      left += kerningWidth;
    }
  }

  /// Gets the bounding rectangle of this object.
  ///
  /// This getter uses lazy initialization to compute the bounding box
  /// only when first accessed, and then caches the result for subsequent calls.
  ///
  /// Returns:
  ///   A [Rect] representing the bounding box of this object.
  ///
  /// Note: If the object's dimensions or position can change, this cached
  /// value may become outdated. In such cases, consider adding a method
  /// to invalidate the cache when necessary.
  IntRect get rectangleOriginal {
    return getBoundingBox(artifacts, useAdjustedRect: false);
  }

  /// The bounding rectangle that encompasses all artifacts in the band.
  ///
  /// This property calculates the smallest rectangle that contains all artifacts,
  /// adjusted for any transformations.
  IntRect get rectangleAdjusted {
    return getBoundingBox(artifacts, useAdjustedRect: true);
  }

  /// Calculates the bounding rectangle that encloses a list of artifacts.
  ///
  /// This static method takes a list of [Artifact] objects and computes the
  /// minimum and maximum coordinates to define a rectangular bounding box
  /// that contains all the artifacts.
  ///
  /// If the input list is empty, this method returns [Rect.zero].
  ///
  /// Returns:
  ///   A [Rect] representing the bounding box of the provided artifacts.
  static IntRect getBoundingBox(
    final List<Artifact> artifacts, {
    bool useAdjustedRect = true,
  }) {
    if (artifacts.isEmpty) {
      return IntRect();
    }

    int minX = artifacts.first.rectFound.left;
    int minY = artifacts.first.rectFound.top;
    int maxX = artifacts.first.rectFound.right;
    int maxY = artifacts.first.rectFound.bottom;

    for (final Artifact artifact in artifacts) {
      final IntRect rect = useAdjustedRect
          ? artifact.rectAdjusted
          : artifact.rectFound;
      minX = min(minX, rect.left);
      minY = min(minY, rect.top);
      maxX = max(maxX, rect.right);
      maxY = max(maxY, rect.bottom);
    }

    return IntRect.fromLTRB(minX, minY, maxX, maxY);
  }

  /// Returns the count of space characters in the artifacts.
  ///
  /// This getter iterates through all artifacts and counts how many
  /// have a matching character of space ' '. It uses fold to
  /// accumulate the count efficiently.
  ///
  /// Returns:
  ///   An integer representing the total number of space characters.
  int get spacesCount => artifacts.fold(
    0,
    (count, a) => a.matchingCharacter == ' ' ? count + 1 : count,
  );

  /// Vertically pads artifacts to match the height of the band.
  ///
  /// This method ensures all artifacts in the band have the same vertical dimensions
  /// by adding empty rows at the top and bottom of each artifact's matrix as needed.
  /// It also adjusts the vertical position of each artifact to align with the band's top edge.
  ///
  /// The process involves:
  /// 1. Calculating the required padding for each artifact
  /// 2. Adding empty rows to the artifact matrices
  /// 3. Adjusting the vertical position of artifacts to align with the band
  /// 4. Recording the band's baseline row on every artifact
  void padVerticallyArtifactToMatchTheBand() {
    int bandTop = rectangleOriginal.top;
    int bandBottom = rectangleOriginal.bottom;

    for (final Artifact artifact in artifacts) {
      // Calculate how many rows to pad at the top
      int rowsToPadTop = (artifact.locationFound.y - bandTop).toInt();

      // Calculate how many rows to pad at the bottom
      int rowsToPadBottom =
          (bandBottom - (artifact.locationFound.y + artifact.rows)).toInt();

      // If padding is needed, add empty matrix rows at the top and bottom
      if (rowsToPadTop > 0 || rowsToPadBottom > 0) {
        // Add the empty rows to the artifact matrix
        artifact.padTopBottom(
          paddingTop: rowsToPadTop,
          paddingBottom: rowsToPadBottom,
        );

        // adjust the location found to be the same as the top of the band
        artifact.locationFound = IntOffset(artifact.locationFound.x, bandTop);
      }
    }

    final int? baselineRow = estimateBaselineRow(artifacts);
    for (final Artifact artifact in artifacts) {
      artifact.baselineRow = baselineRow;
    }
  }

  /// Returns a string representation of this Band.
  @override
  String toString() {
    String title =
        '[${artifacts.length}] Avg(W:${averageWidth.toStringAsFixed(0)}, H:${rectangleAdjusted.height} G:${averageKerning.toStringAsFixed(0)})';

    if (spacesCount > 0) {
      title += ' S[$spacesCount]';
    }

    return title;
  }
}

/// Returns a threshold when sorted gaps show a clear jump in spacing.
///
/// Finds the largest ratio jump in the sorted gaps where the resulting
/// threshold does not exceed [maxThreshold]. This prevents multi-scale gap
/// distributions from pushing the threshold too high.
int tryJumpThreshold(
  List<int> gaps,
  int maxThreshold, {
  int minGapCount = Band._minArtifactsForSpaceDetection,
  double minJumpRatio = Band._spaceGapJumpRatio,
  int midpointDivisor = Band._gapMidpointDivisor,
}) {
  if (gaps.length < minGapCount) {
    return 0;
  }

  double bestRatio = 1.0;
  int bestIndex = -1;

  for (int i = 1; i < gaps.length; i++) {
    final int prev = gaps[i - 1];
    final int current = gaps[i];
    if (prev <= 0) {
      continue;
    }

    final double ratio = current / prev;
    if (ratio <= bestRatio) {
      continue;
    }

    final int candidate = ((prev + current) / midpointDivisor).round();
    if (candidate <= maxThreshold) {
      bestRatio = ratio;
      bestIndex = i;
    }
  }

  if (bestIndex < 0 || bestRatio < minJumpRatio) {
    return 0;
  }

  return ((gaps[bestIndex - 1] + gaps[bestIndex]) / midpointDivisor).round();
}
