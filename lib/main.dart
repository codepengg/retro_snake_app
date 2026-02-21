import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:retro_snake/ui/app_colors.dart';
import 'ui/start_screen.dart';
import 'ui/game_over_screen.dart';
import 'game/snake_game.dart';

/// Font family name for the retro font
const String kRetroFontFamily = 'PressStart2P';

/// Fallback monospace font family
const String kFallbackFontFamily = 'monospace';

/// Check if the custom font asset exists
Future<bool> _validateFontExists() async {
  try {
    // Check if the font file exists in assets
    await rootBundle.load('assets/fonts/PressStart2P.ttf');
    debugPrint('✅ Font validation: PressStart2P.ttf found');
    return true;
  } catch (e) {
    debugPrint('⚠️ Font validation: PressStart2P.ttf not found, falling back to monospace');
    return false;
  }
}

/// Get the appropriate font family based on availability
String _getFontFamily(bool fontExists) {
  return fontExists ? kRetroFontFamily : kFallbackFontFamily;
}

void main() async {
  // Ensure Flutter is initialized
  WidgetsFlutterBinding.ensureInitialized();
  
  // Validate font existence
  final bool fontExists = await _validateFontExists();
  final String activeFont = _getFontFamily(fontExists);
  
  // Set preferred orientations (optional - for mobile)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  runApp(RetroSnakeApp(fontFamily: activeFont));
}

/// Main application class untuk Retro Snake game
class RetroSnakeApp extends StatelessWidget {
  final String fontFamily;
  
  const RetroSnakeApp({super.key, required this.fontFamily});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(400, 800),
      minTextAdapt: true,
      builder: (_, __) => MaterialApp(
        title: 'Retro Snake',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: const ColorScheme.dark(
            primary: AppColors.primary,
            secondary: AppColors.secondary,
            tertiary: AppColors.tertiary,
            surface: AppColors.surface,
          ),
          fontFamily: 'Courier',
          textTheme: TextTheme(
            displayLarge: TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: const [kFallbackFontFamily],
              color: Colors.white,
              fontWeight: FontWeight.normal,
            ),
            displayMedium: TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: const [kFallbackFontFamily],
              color: Colors.white,
              fontWeight: FontWeight.normal,
            ),
            displaySmall: TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: const [kFallbackFontFamily],
              color: Colors.white,
              fontWeight: FontWeight.normal,
            ),
            bodyLarge: TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: const [kFallbackFontFamily],
              color: Colors.white,
              fontWeight: FontWeight.normal,
            ),
            bodyMedium: TextStyle(
              fontFamily: fontFamily,
              fontFamilyFallback: const [kFallbackFontFamily],
              color: Colors.white,
              fontWeight: FontWeight.normal,
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: AppColors.primary,
              side: const BorderSide(
                color: AppColors.primary,
                width: 2,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const StartScreen(),
          '/game': (context) => const GameWrapper(),
          '/game-over': (context) => const GameOverScreen(),
        },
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
      ),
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
