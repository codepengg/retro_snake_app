import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:retro_snake/main.dart';
import 'package:retro_snake/ui/game_over_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RetroSnakeApp', () {
    testWidgets('start screen shows the title and menu', (tester) async {
      await tester.pumpWidget(const RetroSnakeApp());
      await tester.pump();

      expect(find.text('RETRO\nSNAKE'), findsOneWidget);
      expect(find.text('START GAME'), findsOneWidget);
      expect(find.text('HOW TO PLAY'), findsOneWidget);
      expect(find.text('HIGH SCORES'), findsOneWidget);
    });

    testWidgets('registers the retro font family', (tester) async {
      await tester.pumpWidget(const RetroSnakeApp());
      await tester.pump();

      final theme = Theme.of(tester.element(find.text('START GAME')));
      expect(theme.textTheme.bodyMedium?.fontFamily, kRetroFontFamily);
    });

    testWidgets('HOW TO PLAY opens and closes a dialog', (tester) async {
      await tester.pumpWidget(const RetroSnakeApp());
      await tester.pump();

      await tester.tap(find.text('HOW TO PLAY'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('CLOSE'), findsOneWidget);

      await tester.tap(find.text('CLOSE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('CLOSE'), findsNothing);
    });
  });

  group('GameOverScreen', () {
    // The screen pops back to Routes.home, so that route must exist and must
    // sit below the game over screen in the stack.
    Widget wrap(Widget child) => MaterialApp(
      initialRoute: Routes.home,
      routes: {
        Routes.home: (_) => const Scaffold(),
        Routes.gameOver: (_) => child,
      },
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute(
          settings: const RouteSettings(name: Routes.home),
          builder: (_) => const Scaffold(),
        ),
        MaterialPageRoute(
          settings: const RouteSettings(name: Routes.gameOver),
          builder: (_) => child,
        ),
      ],
    );

    testWidgets('celebrates a score that beats the stored best', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'high_score': 50});

      await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 120)));
      await tester.pump();
      await tester.pump();

      expect(find.text('★ NEW HIGH SCORE! ★'), findsOneWidget);
      expect(find.text('000120'), findsWidgets);
    });

    testWidgets('does not celebrate a score below the stored best', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'high_score': 500});

      await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 120)));
      await tester.pump();
      await tester.pump();

      expect(find.text('★ NEW HIGH SCORE! ★'), findsNothing);
    });

    testWidgets('persists a new best to SharedPreferences', (tester) async {
      SharedPreferences.setMockInitialValues({'high_score': 50});

      await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 120)));
      await tester.pump();
      await tester.pump();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('high_score'), 120);
    });

    testWidgets('shows YOU WIN when the board was completed', (tester) async {
      await tester.pumpWidget(
        wrap(const GameOverScreen(finalScore: 999, isWin: true)),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('YOU\nWIN'), findsWidgets);
      expect(find.text('GAME\nOVER'), findsNothing);
    });

    testWidgets('shows GAME OVER on a normal death', (tester) async {
      await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 10)));
      await tester.pump();
      await tester.pump();

      expect(find.text('GAME\nOVER'), findsWidgets);
    });

    testWidgets('keeps the same motivational message across rebuilds', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 10)));
      await tester.pump();
      await tester.pump();

      String messageOnScreen() {
        final texts = tester.widgetList<Text>(find.byType(Text));
        return texts
            .map((t) => t.data ?? '')
            .firstWhere(
              (d) => d.endsWith('!') && d.contains(' '),
              orElse: () => '',
            );
      }

      final first = messageOnScreen();
      expect(first, isNotEmpty);

      // The countdown ticks setState once per second; the message must not
      // reshuffle with it.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(messageOnScreen(), first);
    });
  });
}
