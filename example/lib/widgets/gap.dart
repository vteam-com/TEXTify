import 'package:flutter/widgets.dart';

const int _gapValue = 20;

/// Creates a gap widget with a fixed size.
///
/// This function returns a [SizedBox] with both width and height set to a
/// constant value (_gapValue), creating a consistent spacing element
/// throughout the application.
///
/// Returns:
///   A [Widget] that creates a fixed-size gap for layout purposes.
Widget gap() {
  return SizedBox(height: _gapValue.toDouble(), width: _gapValue.toDouble());
}
