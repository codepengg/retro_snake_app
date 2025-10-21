import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ui/start_screen.dart';
import 'ui/game_over_screen.dart';
import 'game/snake_game.dart';

void main() {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set preferred orientations (optional - for mobile)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  runApp(const RetroSnakeApp());
}

/// Main application class untuk Retro Snake game
class RetroSnakeApp extends StatelessWidget {
  const RetroSnakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Retro Snake',
      debugShowCheckedModeBanner: false,
      
      // Tema retro dengan warna gelap
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D0D0D),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00FF41), // Neon green
          secondary: Color(0xFFBF00FF), // Neon purple
          tertiary: Color(0xFF00BFFF), // Neon blue
          background: Color(0xFF0D0D0D), // Dark background
          surface: Color(0xFF1A1A1A), // Slightly lighter surface
        ),
        
        // Font family default (fallback jika custom font tidak tersedia)
        fontFamily: 'Courier', // Monospace fallback
        textTheme: const TextTheme(
          displayLarge: TextStyle(
            fontFamily: 'PressStart2P',
            color: Colors.white,
            fontWeight: FontWeight.normal,
          ),
          displayMedium: TextStyle(
            fontFamily: 'PressStart2P',
            color: Colors.white,
            fontWeight: FontWeight.normal,
          ),
          displaySmall: TextStyle(
            fontFamily: 'PressStart2P',
            color: Colors.white,
            fontWeight: FontWeight.normal,
          ),
          bodyLarge: TextStyle(
            fontFamily: 'PressStart2P',
            color: Colors.white,
            fontWeight: FontWeight.normal,
          ),
          bodyMedium: TextStyle(
            fontFamily: 'PressStart2P',
            color: Colors.white,
            fontWeight: FontWeight.normal,
          ),
        ),
        
        // Button theme untuk retro buttons
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFF00FF41),
            side: const BorderSide(
              color: Color(0xFF00FF41),
              width: 2,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),
      ),
      
      // Initial route
      initialRoute: '/',
      
      // Route definitions
      routes: {
        '/': (context) => const StartScreen(),
        '/game': (context) => const GameWrapper(),
        '/game-over': (context) => const GameOverScreen(),
      },
      
      // Route generator untuk passing arguments
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/game-over':
            final args = settings.arguments as Map<String, dynamic>?;
            return MaterialPageRoute(
              builder: (context) => GameOverScreen(
                finalScore: args?['score'],
              ),
            );
          default:
            return null;
        }
      },
    );
  }
}

/// Wrapper untuk game yang menangani lifecycle dan state management
class GameWrapper extends StatefulWidget {
  const GameWrapper({super.key});

  @override
  State<GameWrapper> createState() => _GameWrapperState();
}

class _GameWrapperState extends State<GameWrapper> {
  @override
  void initState() {
    super.initState();
    // Bisa menambahkan initialization logic di sini jika diperlukan
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Handle back button - kembali ke start screen
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.pushReplacementNamed(context, '/');
        }
      },
      child: const SnakeGame(),
    );
  }
}
