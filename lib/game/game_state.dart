import 'dart:math';
import 'package:flutter/foundation.dart';

/// Enumerasi untuk arah pergerakan snake
enum Direction { up, down, left, right }

/// Enumerasi untuk status game
enum GameStatus { menu, playing, paused, gameOver, win }

/// Kelas untuk merepresentasikan posisi dalam grid
class Position {
  final int x;
  final int y;

  const Position(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Position &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;

  @override
  String toString() => 'Position($x, $y)';
}

/// Kelas untuk mengelola state dan logic game Snake
class GameState {
  // Ukuran grid dinamis
  final int gridWidth;
  final int gridHeight;

  // State variables
  List<Position> _snake = [];
  Position _food = const Position(0, 0);
  Direction _direction = Direction.right;
  Direction _nextDirection = Direction.right;
  GameStatus _status = GameStatus.menu;
  int _score = 0;
  int _highScore = 0;
  final Random _random = Random();
  bool _lastAteFood = false;
  // Konstruktor menerima gridWidth dan gridHeight
  GameState({required this.gridWidth, required this.gridHeight});

  // Getters
  List<Position> get snake => List.unmodifiable(_snake);
  Position get food => _food;
  Direction get direction => _direction;
  GameStatus get status => _status;
  int get score => _score;
  int get highScore => _highScore;

  /// Inisialisasi game baru
  void initializeGame() {
    debugPrint('🚀 Initializing new game...');
    // Ensure initial snake position is well within bounds (safe margin from edges)
    final int safeX = gridWidth ~/ 2;
    final int safeY = gridHeight ~/ 2;
    // Validate safe position is within bounds
    assert(
      safeX >= 2 && safeX < gridWidth - 2,
      'Safe X position out of bounds',
    );
    assert(safeY >= 0 && safeY < gridHeight, 'Safe Y position out of bounds');
    _snake = [
      Position(safeX, safeY),
      Position(safeX - 1, safeY),
      Position(safeX - 2, safeY),
    ];
    _direction = Direction.right;
    _nextDirection = Direction.right;
    _score = 0;
    _status = GameStatus.playing;
    _lastAteFood = false;
    _generateFood();
    debugPrint(
      '✅ Game initialized - Snake at ($safeX, $safeY), Length: ${_snake.length}, Status: $_status',
    );
  }

  /// Set high score dari SharedPreferences
  void setHighScore(int score) {
    _highScore = score;
  }

  /// Update status game
  void setStatus(GameStatus status) {
    _status = status;
  }

  /// Set arah pergerakan snake (dengan validasi)
  void setDirection(Direction newDirection) {
    // Log direction change attempt
    debugPrint('🐍 Direction change requested: $_direction -> $newDirection');

    // Cegah snake berbelok 180 derajat
    if (_isOppositeDirection(newDirection, _direction)) {
      debugPrint('❌ Direction change blocked: Opposite direction not allowed');
      return;
    }

    _nextDirection = newDirection;
    debugPrint(
      '✅ Direction change accepted: Next direction set to $newDirection',
    );
  }

  /// Cek apakah dua arah berlawanan
  bool _isOppositeDirection(Direction dir1, Direction dir2) {
    return (dir1 == Direction.up && dir2 == Direction.down) ||
        (dir1 == Direction.down && dir2 == Direction.up) ||
        (dir1 == Direction.left && dir2 == Direction.right) ||
        (dir1 == Direction.right && dir2 == Direction.left);
  }

  /// Update game state (dipanggil setiap frame)
  bool update() {
    try {
      if (_status != GameStatus.playing) return false;

      // Update direction
      if (_direction != _nextDirection) {
        debugPrint(
          '🔄 Direction updated in game loop: $_direction -> $_nextDirection',
        );
      }
      _direction = _nextDirection;

      // Calculate new head position
      Position head = _snake.first;
      Position newHead;

      switch (_direction) {
        case Direction.up:
          newHead = Position(head.x, head.y - 1);
          break;
        case Direction.down:
          newHead = Position(head.x, head.y + 1);
          break;
        case Direction.left:
          newHead = Position(head.x - 1, head.y);
          break;
        case Direction.right:
          newHead = Position(head.x + 1, head.y);
          break;
      }

      // Check collision with walls with detailed debugging
      bool wallCollision = false;
      String collisionType = '';

      if (newHead.x < 0) {
        wallCollision = true;
        collisionType = 'LEFT WALL';
        debugPrint('🚧 WALL COLLISION DETECTED: $collisionType');
        debugPrint('   Snake head X: ${newHead.x} (< 0 - OUT OF BOUNDS)');
      } else if (newHead.x >= gridWidth) {
        wallCollision = true;
        collisionType = 'RIGHT WALL';
        debugPrint('🚧 WALL COLLISION DETECTED: $collisionType');
        debugPrint(
          '   Snake head X: ${newHead.x} (>= $gridWidth - OUT OF BOUNDS)',
        );
      }

      if (newHead.y < 0) {
        wallCollision = true;
        collisionType += '${collisionType.isEmpty ? '' : ' & '}TOP WALL';
        debugPrint('🚧 WALL COLLISION DETECTED: TOP WALL');
        debugPrint('   Snake head Y: ${newHead.y} (< 0 - OUT OF BOUNDS)');
      } else if (newHead.y >= gridHeight) {
        wallCollision = true;
        collisionType += '${collisionType.isEmpty ? '' : ' & '}BOTTOM WALL';
        debugPrint('� WALL COLLISION DETECTED: BOTTOM WALL');
        debugPrint(
          '   Snake head Y: ${newHead.y} (>= $gridHeight - OUT OF BOUNDS)',
        );
      }

      if (wallCollision) {
        debugPrint('💥 GAME OVER: Wall collision detected!');
        debugPrint('   Collision Type: $collisionType');
        debugPrint('   Snake head position: (${newHead.x}, ${newHead.y})');
        debugPrint(
          '   Valid grid bounds: (0,0) to (${gridWidth - 1},${gridHeight - 1})',
        );
        debugPrint('   Snake direction: $_direction');
        debugPrint('   Snake length: ${_snake.length}');
        _status = GameStatus.gameOver;
        return true; // Game over
      }

      // Log valid movement for debugging
      debugPrint(
        '✅ Valid move: Snake head (${newHead.x}, ${newHead.y}) within bounds (0,0) to (${gridWidth - 1},${gridHeight - 1})',
      );

      // Check collision with snake body
      if (_snake.contains(newHead)) {
        debugPrint(
          '💥 SELF COLLISION! Snake head would hit body at position: (${newHead.x}, ${newHead.y})',
        );
        debugPrint('🐍 Current snake positions: $_snake');
        _status = GameStatus.gameOver;
        return true; // Game over
      }

      // Move snake
      _snake.insert(0, newHead);

      // Check if food is eaten
      if (newHead == _food) {
        _score += 10;
        _lastAteFood = true;
        _generateFood();
        // Snake grows (don't remove tail)
      } else {
        // Remove tail (snake doesn't grow)
        _lastAteFood = false;
        _snake.removeLast();
      }

      return false; // Continue game
    } catch (e) {
      debugPrint('❌ Error in game state update: $e');
      _status = GameStatus.gameOver;
      return true; // Force game over on error
    }
  }

  /// Consume and reset the one-tick ate-food flag
  bool consumeAteFoodFlag() {
    final ate = _lastAteFood;
    _lastAteFood = false;
    return ate;
  }

  /// Generate posisi makanan baru
  void _generateFood() {
    try {
      // Check if grid is full (win condition)
      // Snake length can reach totalCells - 1 because food occupies one cell
      final int totalCells = gridWidth * gridHeight;
      if (_snake.length >= totalCells - 1) {
        debugPrint(
          '🏆 Grid is full! Snake length: ${_snake.length}, Total cells: $totalCells - Player wins!',
        );
        _status = GameStatus.win;
        return;
      }

      Position? newFood;
      int attempts = 0;
      const maxAttempts = 50;

      do {
        // Random position within grid bounds
        newFood = Position(
          _random.nextInt(gridWidth), // 0 to gridWidth-1
          _random.nextInt(gridHeight), // 0 to gridHeight-1
        );
        attempts++;

        // Safety check to prevent infinite loop
        if (attempts >= maxAttempts) {
          debugPrint(
            '⚠️ Food generation reached max attempts, using systematic fallback',
          );
          newFood = null;
          // Systematic scan to find a free cell
          for (int y = 0; y < gridHeight; y++) {
            for (int x = 0; x < gridWidth; x++) {
              final candidate = Position(x, y);
              if (!_snake.contains(candidate)) {
                newFood = candidate;
                break;
              }
            }
            if (newFood != null) break;
          }

          // If no free cell found, check for win condition
          if (newFood == null) {
            debugPrint('🏆 No free cells found! Player wins!');
            _status = GameStatus.win;
            return;
          }
          break;
        }
      } while (_snake.contains(newFood));

      // Final validation before setting food position
      if (newFood.x >= 0 &&
          newFood.x < gridWidth &&
          newFood.y >= 0 &&
          newFood.y < gridHeight &&
          !_snake.contains(newFood)) {
        _food = newFood;
        debugPrint(
          '🍎 New food generated at position: (${newFood.x}, ${newFood.y}) after $attempts attempts',
        );
      } else {
        // As a last resort, scan again to be absolutely sure we don't crash or place invalid food
        debugPrint('❌ Invalid food position generated, filtering fallback..');
        for (int y = 0; y < gridHeight; y++) {
          for (int x = 0; x < gridWidth; x++) {
            final candidate = Position(x, y);
            if (!_snake.contains(candidate)) {
              _food = candidate;
              debugPrint(
                '✅ Fallback food placed at: (${candidate.x}, ${candidate.y})',
              );
              return;
            }
          }
        }
        // If we get here, the user really won, but just in case
        _status = GameStatus.win;
      }
    } catch (e) {
      debugPrint('❌ Error generating food: $e, using emergency fallback');
      _food = const Position(1, 1);
    }
  }

  /// Reset game state untuk game baru
  void reset() {
    initializeGame();
  }

  /// Pause/resume game
  void togglePause() {
    if (_status == GameStatus.playing) {
      _status = GameStatus.paused;
    } else if (_status == GameStatus.paused) {
      _status = GameStatus.playing;
    }
  }
}
