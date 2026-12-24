<!-- markdownlint-disable MD024 -->

# Changelog

All notable changes to this project will be documented in this file.

## 0.5.6 2026-12-24

### Added

- `CharacterDefinition.descendsBelowBaseline` (stored in `assets/matrices.json`, `false` when absent) and `CharacterDefinitions.setDescendsBelowBaseline`: whether a character reaches below the text baseline, measured from renders. Punctuation is only compared with templates that agree, so a period is not read as a comma.
- `Artifact.baselineRow`: the row below the text line's baseline, set when a band pads its artifacts; punctuation is matched in the cap-height-to-baseline frame the templates use.
- `band_spacing.dart`: `reconcileFixedPitchSpaces` re-decides a recognized line's spaces where its glyphs sit on a fixed pitch, and `monospacePitch` tells a monospace line (glyphs of different widths in equal slots) from proportional text.
- `Band.insertSpaceAt`: inserts a space artifact into the blank between two artifacts, however narrow.
- `Band.wordGapThreshold`: the narrowest gap read as a word space when the band's spaces were detected.
- `CharacterDefinition.bestFontHistogramSimilarity`: the histogram similarity of the character's closest template font, and `clearHistogramCache` to refresh cached histograms after its matrices change.
- `tool/update_font_templates_test.dart` renders at 40 px (smoother templates), includes Courier (Courier Prime), keeps the indented JSON layout, and takes `TEMPLATE_SET=letters|digits|symbols|all`, `TEMPLATE_CHARS`, `TEMPLATE_FONTS` and `TEMPLATE_MODE=images|flags`.

### Changed

- 2-11x faster recognition: scores are cached per artifact, grids are compared 8 pixels at a time, and `assets/matrices.json` shrinks from 43.5 MB to 1.5 MB.
- `getMatchingScoresOfNormalizedMatrix` returns a new list on every call (the cached scores stay internal), so callers may sort or edit it.
- `CharacterDefinitions.getMatrix` returns a copy; change templates with `upsertTemplate`.
- Recognition: stacked glyphs (`:`, `;`, `i`, `!`, `=`) are compared with templates of the same shape, lowercase/uppercase twins (`c o s u v w x z`) are cased by height, punctuation is ranked by its best template font, and the duplicate `-` template is removed. Raw (pre-post-processing) reads improve; OCR eval stays at 100%.
- Spacing: a narrow glyph in a fixed-width slot is no longer framed by spaces. On monospace lines a space is kept only where glyph centres are more than one slot apart (`57 . 48` → `57.48`, `2022 . 05 . 05` → `2022.05.05`); between tabular digits a space is dropped when the gap, less the blank a narrower digit leaves in its slot, is under the line's word gap (`941 05` → `94105`). Spaces added while assembling a line are now space artifacts, so a band's artifacts spell its line. Raw (pre-post-processing) reads improve; OCR eval stays at 100%.
- Spacing in small text: the narrowest word gap is a third of the line's tallest glyph instead of a fixed 6 columns, never more (`Name:John` → `Name: John` at 12 px; text 16 px and taller is unchanged). A mark tied with a digit reading beside a digit reads as the digit (`]5` → `15`).
- Monospace lines are recognized from glyph geometry: a line is monospace when its centre distances do not grow with glyph widths and every centre sits on one regular grid. Courier New with letter spacing is now detected, so its stray spaces go and its word spaces stay (`abcde fghij` → `abcdefghij`, `() {} []` → `(){}[]`).
- Spacing in proportional text: when a line's gaps grow gradually with no clear jump, a word space must be at least 1.5 times the widest gap left between letters; otherwise the threshold moves up to the next such break, or there is no space. Straight-sided pairs no longer read as words apart (Arial `ABCDEFGH IJKL` → `ABCDEFGHIJKL`, Times `() {} []` → `(){}[]`). `Band.separatedSpaceThreshold` exposes the rule.
- Recognition: template candidates are pre-ranked by their closest font as well as by the average of all fonts, so a font-specific shape (Courier's slab-serif `I` and `l`) is scored instead of dropped (`ABCDEFGHT` → `ABCDEFGHI`, `kimn` → `klmn`). A `T` whose foot serif spans up to 0.8 of its top bar is no longer re-read as `I`; an `I` has serifs of equal width.
- Casing: a line of 24 or more letters all read lowercase stays lowercase however few words it has (`abcdefghijklmnopqrstuvwxyz` was sentence-cased to `Abcdefghijklmnopqrstuvwxyz`).
- Histogram pre-ranking compares each template in one pass over typed lists, which pays for scoring every template font.
- `normalizeNumericGaps` no longer inserts a decimal point before a number that already has one (`3 l2.99` stayed two numbers instead of becoming `3.12.99`).

### Fixed

- `CharacterDefinitions.upsertTemplate` refreshes the cached histograms of a character it updates, so pre-ranking no longer uses its old templates.

### Example

- EditScreen shows the matrix actually used for matching.
- New dashboard layout that fills the window: Source and Results side by side on top, Steps below. A collapsed panel shrinks to its header and gives its space to the open ones, and each panel header summarizes its content (size, score, artifacts, timing). The app bar is gone.
- Viewers start fitted to their frame, with a Fit button; zooming out stops at fit.
- Results show one row per line with Found/Final/Expected labels (they no longer misalign when the dictionary is off), and a Copy text button.
- Steps: the Dilate slider refreshes only the preview (OCR does not use dilation); the timeout is shown in seconds; Reset settings keeps the zoom.
- Samples are chosen from a picker that flags samples without expected text. Clipboard paste works with Cmd+V / Ctrl+V. Generate saves font size and colors, and its Reset can be undone.
- Changing settings reprocesses the image after a 400 ms pause. Previews now repaint when Generate-tab settings change, and saved settings apply before the first OCR run.

## 0.5.5 2026-12-20

### Added

- `rgbaToBlackOnWhite(pixels, width, height)` in `image_helpers.dart`: converts a raw RGBA buffer to a black-on-white buffer, for callers that already hold pixel bytes (e.g. background isolates). `imageToBlackOnWhite` now uses it.

### Example

- Panels show an animated busy state while results are recomputed; out-of-date results are dimmed and never shown as current.
- Fixed results from older runs overwriting newer ones, and switching source tabs reusing the previous tab's image.
- Replaced `flutter_colorpicker` with a built-in color swatch picker.
- Fixed a TabBar crash when restoring the last selected tab.
- Restructured to reach 100% `fcheck` compliance.

### Changed

- `tool/check.sh` also runs `fcheck --strict` on the example, and stops with a summary when a step fails.

## 0.5.4 2026-05-01

### Changed

- Improved OCR accuracy for all test images (now 100% on all reference assets and generated images)
- Major refactor of post-processing pipeline for better modularity and maintainability
- Updated test suite and evaluation harness for stricter correctness and coverage
- Improved handling of punctuation, numbers, and mixed-case text
- Fixed edge cases in band splitting and artifact merging
- Updated English dictionary and normalization logic

## 0.5.3 (unpublished)

**Note:** Version 0.5.3 was never published to pub.dev.

- Split tests into two runs "No English dictionary" and "with English dictionary"

## 0.5.2 : 2026-02-06

### Changed

- Quiet OCR eval output by default; keep verbose output when explicitly requested.
- Documentation and comment accuracy updates across the project.

## 0.5.1 : 2026-02-05

### Changed

- Replace magic numbers with named constants across core OCR components for clarity and maintainability.
- Added `fcheck` to the verification process.

## 0.5.0 : 2025-12-27

### Breaking Changes

- Refactored Textify class to use TextifyConfig exclusively for configuration
- **Removed deprecated setters from Textify class**: `applyDictionary`, `excludeLongLines`, `dilatingSize`, and `innerSplit`. Use `TextifyConfig` instead when creating Textify instances.

### Updated

- sdk: ^3.10.0
- flutter: ">=3.38.5"
- Use the GLAD tool to generate the Layer Diagram

## 0.4.7 : 2025-10-16

### Changed

- Fix LINT warnings

## 0.4.6 : 2025-10-16

### Updated

- Dart: 3.9.2
- Flutter: 3.35.6

### Changed

- remove all "this."
- deprecated ".scale()"

## 0.4.5 : 2025-07-03

### Updated

- Dart: 3.8.1
- Flutter: 3.32.0
- flutter_lints: ^6.0.0

## 0.4.4 : 2025-04-22

### Updated

- add more English words
- Example: update package [pasteboard: ^0.4.0]

## 0.4.3 : 2025-04-07

### Added

- more API Documentation, PANA is now reporting 100% documentation coverage.

## 0.4.2 : 2025-04-06

### Added

- Example: Popup shoing detail of artifact
- 100% code coverage form tests

### Changed

- Improve character matching by matrix splitting when character matching score is low

## 0.4.1 : 2025-04-05

### Changed

- Improvement text matchings, now using average score of all templates fonts
- Code Coverage 99.3%
- Doc comments

## 0.4.0 : 2025-04-04

### Added

- Support for connected characters

### Changed

- Performance improvements
- Increased code coverage to 99.1%

## 0.3.4 : 2025-01-14

### Added

- 300 more English words to dictionary

### Fixed

- Dashboard "Apply Dictionary" functionality

## 0.3.3 : 2025-01-13

### Added

- New examples : "Simplified" and "Dashboard"

## 0.3.2 : 2025-01-09

### Changed

- Improved API documentation and comments in `correction.dart`

## 0.3.1 : 2025-01-09

### Changed

- Updated README.md to show examples of good clean vs problematic text in input images
- Improved example using the sample of "Good Clean Image"

## 0.3.0 : 2025-01-07

### Added

- Optional operation mode of AutoCorrection using English Dictionary and AutoCassing of words

### Changed

- Updated minimum SDK requirements : >=3.6.0, flutter : >=3.27.0

## 0.2.0 : 2024-12-16

### Changed

- Adjusted band tolerance to 50% (was 80%)
- Adjusted word gap to 50% (was 75%)
- Adjusted gray scale to 190 (was 128)
  
## 0.1.9 : 2024-12-15

### Added

- Unit test for converting PNG image to text

## 0.1.8 : 2024-12-15

### Changed

- Updated README.md
- Updated documentation in `band.dart` and `matrix.dart`

## 0.1.7 : 2024-12-14

### Changed

- Fixed deprecated warning for Flutter 3.27.0
- Updated packages

## 0.1.6 : 2024-10-13

### Changed

- Improved Band assignment of artifacts
- Major refactoring
  
## 0.1.5 : 2024-10-12

### Changed

- Updated Matrices.json to achieve 100% match for the 4 fonts at size 40
- Refactored and cleaned up code

## 0.1.4 : 2024-10-10

### Changed

- Removed `image_pipeline.dart`
- Renamed "Encloser" to "Enclosure"
  
## 0.1.3 : 2024-10-09

### Changed

- Updated README.md
- Updated Example/Dashboard

### Fixed

- Fixed enclosure count for 'R'

## 0.1.2 : 2024-10-08

### Added

- Support for characters : ! @ # & * - + = { } [ ] < > ?

## 0.1.1 : 2024-10-06

### Changed

- Used embedded fonts for generating template [Arial, Courier, Helvetica, Times New Roman]

## 0.1.0 : 2024-10-03

### Changed

- Removed unused functions
- Made functions private
- Documented code

## 0.0.9 : 2024-10-02

### Changed

- Refactored to handle Bands and detect spaces

## 0.0.8 : 2024-10-01

### Added

- Documented public API - Artifact, Band, CharacterDefinitions

## 0.0.7 : 2024-10-01

### Added

- Support for characters : $ ; \

### Changed

- Refactored to enable better editing of templates

## 0.0.6 : 2024-10-01

### Added

- Documented Matrix.dart

### Changed

- Performance improvement : avoid scoring the Artifact for space " "

### Fixed

- Bug in the Example:Edit Screen

## 0.0.5 : 2024-09-30

### Added

- New top-level API "String getTextFromImage(IMAGE)"

### Changed

- Ran `dart format .`

## 0.0.4 : 2024-09-30

### Added

- Linked package to GitHub repo : <https://github.com/vteam-com/textify>

## 0.0.3 : 2024-09-30

### Changed

- Updated README.md

## 0.0.2 : 2024-09-30

### Added

- Support for characters-allowed

### Changed

- Updated Example - When pasting, just show the resulting text

### Fixed

- Fixed many typos

## 0.0.1 : 2024-09-23

### Added

- Initial implementation
