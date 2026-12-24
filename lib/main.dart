import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/home_screen.dart';
import 'services/prefs_service.dart';
import 'services/sprite_bank.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Mode paysage obligatoire pour profiter de la course et des personnages en grand format
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await PrefsService.instance.load();
  await SpriteBank.instance.loadAll();

  runApp(const GarconLaLineaApp());
}

class GarconLaLineaApp extends StatelessWidget {
  const GarconLaLineaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GARÇON ! - Panique en Terrasse',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF003B9E),
        fontFamily: 'sans-serif',
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          surface: Color(0xFF003B9E),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
