import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:retro_snake/ui/app_colors.dart';
import 'package:retro_snake/ads/ad_manager.dart';
import 'ui/start_screen.dart';
import 'ui/game_over_screen.dart';
import 'game/snake_game.dart';

/// Font family name for the retro font.
///
/// Declared in `pubspec.yaml` under `flutter: fonts:`, so it is guaranteed to be
/// bundled. [kFallbackFontFamily] covers the case where a platform fails to
/// render a glyph the retro font does not contain.
const String kRetroFontFamily = 'PressStart2P';

/// Fallback font family for glyphs missing from the retro font.
const String kFallbackFontFamily = 'monospace';

/// Route names.
abstract final class Routes {
  static const String home = '/';
  static const String game = '/game';
  static const String gameOver = '/game-over';
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await AdManager.initializeAds();
  AdManager.loadInterstitialAd();

  runApp(const RetroSnakeApp());
}

/// Main application widget for the Retro Snake game.
class RetroSnakeApp extends StatelessWidget {
  const RetroSnakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(400, 800),
      minTextAdapt: true,
      builder: (_, _) => MaterialApp(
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
          // Applies to every Text in the app unless overridden locally.
          fontFamily: kRetroFontFamily,
          fontFamilyFallback: const [kFallbackFontFamily],
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary, width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ),
        initialRoute: Routes.home,
        routes: {
          Routes.home: (context) => const StartScreen(),
          Routes.game: (context) => const SnakeGame(),
          Routes.gameOver: (context) => const GameOverScreen(),
        },
      ),
    );
  }
}
