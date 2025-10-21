import 'dart:math';
import 'package:flutter/material.dart';
import 'game_state.dart';

/// CustomPainter untuk menggambar game Snake dengan tema retro neon
class SnakePainter extends CustomPainter {
  final GameState gameState;
  final Animation<double> glitchAnimation;
  final double cellSize;

  // Warna tema retro neon
  static const Color neonGreen = Color(0xFF00FF41);
  static const Color neonPurple = Color(0xFFBF00FF);
  static const Color neonBlue = Color(0xFF00BFFF);
  static const Color darkBackground = Color(0xFF0D0D0D);
  static const Color gridColor = Color(0xFF1A1A1A);

  SnakePainter({
    required this.gameState,
    required this.glitchAnimation,
    required this.cellSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Calculate fixed game area dimensions based on grid and cell size
    final double gameWidth = GameState.gridWidth * cellSize;
    final double gameHeight = GameState.gridHeight * cellSize;
    
    // Use fixed game dimensions regardless of container size to prevent changes
    final Size gameSize = Size(gameWidth, gameHeight);
    
    // Strict clipping to exact game boundaries
    canvas.clipRect(Rect.fromLTWH(0, 0, gameWidth, gameHeight));
    
    // Gambar background with fixed size
    _drawBackground(canvas, gameSize);
    
    // Gambar grid with fixed size
    _drawGrid(canvas, gameSize);
    
    // Gambar makanan with boundary validation
    _drawFood(canvas, gameSize);
    
    // Gambar snake with boundary validation
    _drawSnake(canvas, gameSize);
    
    // Gambar efek glitch jika game over
    if (gameState.status == GameStatus.gameOver) {
      _drawGlitchEffect(canvas, gameSize);
    }
  }

  /// Gambar background dengan efek subtle gradient
  void _drawBackground(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 1.0,
        colors: [
          darkBackground,
          const Color(0xFF050505),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
  }

  /// Gambar grid dengan garis tipis neon
  void _drawGrid(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = gridColor.withOpacity(0.15) // Reduced opacity from 0.3 to 0.15
      ..strokeWidth = 0.3 // Reduced from 0.5 to 0.3
      ..style = PaintingStyle.stroke;

    // Gambar garis vertikal
    for (int x = 0; x <= GameState.gridWidth; x++) {
      double posX = x * cellSize;
      canvas.drawLine(
        Offset(posX, 0),
        Offset(posX, GameState.gridHeight * cellSize),
        gridPaint,
      );
    }

    // Gambar garis horizontal
    for (int y = 0; y <= GameState.gridHeight; y++) {
      double posY = y * cellSize;
      canvas.drawLine(
        Offset(0, posY),
        Offset(GameState.gridWidth * cellSize, posY),
        gridPaint,
      );
    }
  }

  /// Gambar makanan dengan efek berkilau
  void _drawFood(Canvas canvas, Size size) {
    final Position food = gameState.food;
    
    final double centerX = (food.x + 0.5) * cellSize;
    final double centerY = (food.y + 0.5) * cellSize;
    final double radius = cellSize * 0.4; // Increased from 0.3 to 0.4 for better visibility

    // Debug print for food rendering
    debugPrint('🍎 Drawing food: Position(${food.x}, ${food.y}), Center($centerX, $centerY), CellSize: $cellSize, Radius: $radius');

    // Stronger glow effect for better visibility
    final Paint glowPaint = Paint()
      ..color = neonPurple.withOpacity(0.7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

    canvas.drawCircle(Offset(centerX, centerY), radius * 1.8, glowPaint);

    // Makanan utama dengan border untuk definisi yang lebih jelas
    final Paint foodPaint = Paint()
      ..color = neonPurple
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(centerX, centerY), radius, foodPaint);

    // Border untuk makanan agar lebih terdefinisi
    final Paint borderPaint = Paint()
      ..color = neonPurple.withAlpha(255)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(Offset(centerX, centerY), radius, borderPaint);

    // Highlight kecil untuk efek 3D
    final Paint highlightPaint = Paint()
      ..color = Colors.white.withOpacity(0.8)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(centerX - radius * 0.3, centerY - radius * 0.3),
      radius * 0.2,
      highlightPaint,
    );
  }

  /// Gambar snake dengan efek neon dan gradient
  void _drawSnake(Canvas canvas, Size size) {
    final List<Position> snake = gameState.snake;
    
    if (snake.isEmpty) {
      return; // Nothing to draw
    }
    
    for (int i = 0; i < snake.length; i++) {
      final Position segment = snake[i];
      
      final bool isHead = i == 0;
      
      final double left = segment.x * cellSize;
      final double top = segment.y * cellSize;
      final double segmentSize = cellSize * 0.9;
      final double offset = (cellSize - segmentSize) / 2;

      final Rect rect = Rect.fromLTWH(
        left + offset,
        top + offset,
        segmentSize,
        segmentSize,
      );

      if (isHead) {
        _drawSnakeHead(canvas, rect);
      } else {
        _drawSnakeBody(canvas, rect, i, snake.length);
      }
    }
  }

  /// Gambar kepala snake dengan efek khusus
  void _drawSnakeHead(Canvas canvas, Rect rect) {
    // Glow effect untuk kepala
    final Paint glowPaint = Paint()
      ..color = neonGreen.withOpacity(0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(4), const Radius.circular(4)),
      glowPaint,
    );

    // Gradient untuk kepala
    final Paint headPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [neonGreen, neonGreen.withOpacity(0.7)],
      ).createShader(rect);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      headPaint,
    );

    // Mata sederhana
    final Paint eyePaint = Paint()
      ..color = darkBackground
      ..style = PaintingStyle.fill;

    final double eyeSize = rect.width * 0.15;
    final double eyeOffsetX = rect.width * 0.25;
    final double eyeOffsetY = rect.height * 0.3;

    canvas.drawCircle(
      Offset(rect.left + eyeOffsetX, rect.top + eyeOffsetY),
      eyeSize,
      eyePaint,
    );
    canvas.drawCircle(
      Offset(rect.right - eyeOffsetX, rect.top + eyeOffsetY),
      eyeSize,
      eyePaint,
    );
  }

  /// Gambar badan snake dengan gradient yang mengecil
  void _drawSnakeBody(Canvas canvas, Rect rect, int index, int totalLength) {
    final double opacity = 1.0 - (index / totalLength * 0.5);
    
    // Glow effect yang mengecil
    final Paint glowPaint = Paint()
      ..color = neonBlue.withOpacity(0.3 * opacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.inflate(2), const Radius.circular(2)),
      glowPaint,
    );

    // Body gradient
    final Paint bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          neonBlue.withOpacity(opacity),
          neonBlue.withOpacity(opacity * 0.6),
        ],
      ).createShader(rect);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1)),
      bodyPaint,
    );
  }

  /// Efek glitch saat game over
  void _drawGlitchEffect(Canvas canvas, Size size) {
    final Paint glitchPaint = Paint()
      ..color = Colors.red.withOpacity(0.3 * glitchAnimation.value)
      ..blendMode = BlendMode.screen;

    // Random rectangles untuk efek glitch
    final Random random = Random(42); // Seed tetap untuk konsistensi
    for (int i = 0; i < 10; i++) {
      final double x = random.nextDouble() * size.width;
      final double y = random.nextDouble() * size.height;
      final double width = random.nextDouble() * 100 + 20;
      final double height = random.nextDouble() * 5 + 2;

      canvas.drawRect(
        Rect.fromLTWH(x, y, width, height),
        glitchPaint,
      );
    }

    // Efek scan lines
    final Paint scanLinePaint = Paint()
      ..color = neonGreen.withOpacity(0.1 * glitchAnimation.value)
      ..strokeWidth = 1;

    for (double y = 0; y < size.height; y += 4) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        scanLinePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true; // Selalu repaint untuk animasi
  }
}