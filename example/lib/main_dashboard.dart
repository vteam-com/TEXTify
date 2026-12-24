// ignore_for_file: unnecessary_this

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:textify_dashboard/home_screen.dart';

const int _colorFromRGBOR = 41;
const int _colorFromRGBOG = 79;
const int _colorFromRGBOB = 138;

/// The entry point of the application. Runs the [MainApp] widget.
void main() {
  runApp(const MainApp());
}

/// Main application widget.
///
/// Entry point of the textify dashboard application.
class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Textify',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const ui.Color.fromRGBO(
            _colorFromRGBOR,
            _colorFromRGBOG,
            _colorFromRGBOB,
            1,
          ),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
