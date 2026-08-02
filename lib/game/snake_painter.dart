import 'dart:math';
import 'package:flutter/material.dart';
import 'package:retro_snake/ui/app_colors.dart';
import 'game_state.dart';

/// CustomPainter untuk menggambar game Snake dengan tema retro neon
class SnakePainter extends CustomPainter {
  final GameState gameState;
  final Animation<double> glitchAnimation;
  final double cellSize;

  // Snapshot of the mutable [gameState] taken at construction time.
  // [GameState] is mutated in place, so the painter cannot detect changes by
  // comparing references in [shouldRepaint] — it compares these instead.
  final Position? _head;
  final int _snakeLength;
  final Position _foodPosition;
  final GameStatus _status;

  SnakePainter({
    required this.gameState,
    required this.glitchAnimation,
    required this.cellSize,
  }) : _head = gameState.snake.isEmpty ? null : gameState.snake.first,
       _snakeLength = gameState.snake.length,
       _foodPosition = gameState.food,
       _status = gameState.status,
       // Drives glitch-effect repaints without going through setState.
       super(repaint: glitchAnimation);

  static const double inset = 4.0; // Margin from box border

  @override
  void paint(Canvas canvas, Size size) {
    // Calculate fixed game area dimensions based on grid and cell size
    final double gameWidth = gameState.gridWidth * cellSize;
    final double gameHeight = gameState.gridHeight * cellSize;

    // Use fixed game dimensions regardless of container size to prevent changes
    final Size gameSize = Size(gameWidth, gameHeight);

    // Strict clipping to slightly inside game boundaries
    canvas.clipRect(
      Rect.fromLTWH(
        inset,
        inset,
        gameWidth - 2 * inset,
        gameHeight - 2 * inset,
      ),
    );

    // Gambar background with fixed size
    _drawBackground(canvas, gameSize);

    // Gambar grid with fixed size and inset
    _drawGrid(canvas, gameSize);

    // Gambar makanan with boundary validation and inset
    _drawFood(canvas, gameSize);

    // Gambar snake with boundary validation and inset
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
        colors: [AppColors.background, const Color(0xFF050505)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
  }

  /// Gambar grid dengan garis tipis neon
  void _drawGrid(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = AppColors.surface
          .withValues(alpha: 0.15) // Reduced opacity from 0.3 to 0.15
      ..strokeWidth =
          0.3 // Reduced from 0.5 to 0.3
      ..style = PaintingStyle.stroke;

    // Gambar garis vertikal
    for (int x = 0; x <= gameState.gridWidth; x++) {
      double posX = x * cellSize + inset;
      canvas.drawLine(
        Offset(posX, inset),
        Offset(posX, gameState.gridHeight * cellSize - inset),
        gridPaint,
      );
    }

    // Gambar garis horizontal
    for (int y = 0; y <= gameState.gridHeight; y++) {
      double posY = y * cellSize + inset;
      canvas.drawLine(
        Offset(inset, posY),
        Offset(gameState.gridWidth * cellSize - inset, posY),
        gridPaint,
      );
    }
  }

  /// Gambar makanan dengan efek berkilau
  void _drawFood(Canvas canvas, Size size) {
    final Position food = gameState.food;
    final double centerX = (food.x + 0.5) * cellSize + inset;
    final double centerY = (food.y + 0.5) * cellSize + inset;
    final double radius = cellSize * 0.4;

    // ...existing code...

    // Stronger glow effect for better visibility
    final Paint glowPaint = Paint()
      ..color = AppColors.secondary.withValues(alpha: 0.7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

    canvas.drawCircle(Offset(centerX, centerY), radius * 1.8, glowPaint);

    // Makanan utama dengan border untuk definisi yang lebih jelas
    final Paint foodPaint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(centerX, centerY), radius, foodPaint);

    // Border untuk makanan agar lebih terdefinisi
    final Paint borderPaint = Paint()
      ..color = AppColors.secondary.withAlpha(255)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(Offset(centerX, centerY), radius, borderPaint);

    // Highlight kecil untuk efek 3D
    final Paint highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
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
      final double left = segment.x * cellSize + inset;
      final double top = segment.y * cellSize + inset;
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
      ..color = AppColors.primary.withValues(alpha: 0.6)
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
        colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.7)],
      ).createShader(rect);

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      headPaint,
    );

    // Mata sederhana
    final Paint eyePaint = Paint()
      ..color = AppColors.background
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
      ..color = AppColors.tertiary.withValues(alpha: 0.3 * opacity)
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
          AppColors.tertiary.withValues(alpha: opacity),
          AppColors.tertiary.withValues(alpha: opacity * 0.6),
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
      ..color = AppColors.danger.withValues(alpha: 0.3 * glitchAnimation.value)
      ..blendMode = BlendMode.screen;

    // Random rectangles untuk efek glitch
    final Random random = Random(42); // Seed tetap untuk konsistensi
    for (int i = 0; i < 10; i++) {
      final double x = random.nextDouble() * size.width;
      final double y = random.nextDouble() * size.height;
      final double width = random.nextDouble() * 100 + 20;
      final double height = random.nextDouble() * 5 + 2;

      canvas.drawRect(Rect.fromLTWH(x, y, width, height), glitchPaint);
    }

    // Efek scan lines
    final Paint scanLinePaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.1 * glitchAnimation.value)
      ..strokeWidth = 1;

    for (double y = 0; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), scanLinePaint);
    }
  }

  @override
  bool shouldRepaint(covariant SnakePainter oldDelegate) {
    return oldDelegate._head != _head ||
        oldDelegate._snakeLength != _snakeLength ||
        oldDelegate._foodPosition != _foodPosition ||
        oldDelegate._status != _status ||
        oldDelegate.cellSize != cellSize;
  }
}
