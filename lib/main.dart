// Digi Vincent - Mini Project 4 (EE 471)
//
// Chat Studio: speak (speech-to-text on the phone) or type -> Backend server 1 (laptop)
//              answers as Vincent van Gogh (SmolLM2-360M-Instruct).
// Art Studio:  prompt + Paint -> Backend server 1 paints with Stable Diffusion (SD-Turbo);
//              Colorize -> Backend server 2 (Django on an Azure VM) returns the image's
//              resolution and a grayscale version.

import 'package:material_ui/material_ui.dart';

import 'home_page.dart';

void main() {
  runApp(const DigiVincentApp());
}

class DigiVincentApp extends StatelessWidget {
  const DigiVincentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Digi Vincent',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE08A2E),
          brightness: Brightness.dark,
        ),
      ),
      home: const HomePage(),
    );
  }
}
