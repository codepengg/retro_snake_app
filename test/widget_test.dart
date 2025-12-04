// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:retro_snake_app/main.dart';

void main() {
  testWidgets('Retro Snake app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const RetroSnakeApp(fontFamily: 'PressStart2P'));

    // Verify that we can find the start screen with title
    expect(find.text('RETRO\nSNAKE'), findsOneWidget);
    expect(find.text('START GAME'), findsOneWidget);
    
    // Verify basic navigation elements exist
    expect(find.text('HIGH SCORES'), findsOneWidget);
    expect(find.text('SETTINGS'), findsOneWidget);
  });
}
