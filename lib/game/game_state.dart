import 'dart:math';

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
      other is Position && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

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

  /// Mirrors [_snake] for O(1) collision and food-placement lookups.
  final Set<Position> _occupied = {};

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
    // The snake starts three cells long facing right, so it needs at least
    // three columns of room behind the head.
    final int safeX = (gridWidth ~/ 2).clamp(2, gridWidth - 1);
    final int safeY = (gridHeight ~/ 2).clamp(0, gridHeight - 1);

    _snake = [
      Position(safeX, safeY),
      Position(safeX - 1, safeY),
      Position(safeX - 2, safeY),
    ];
    _occupied
      ..clear()
      ..addAll(_snake);

    _direction = Direction.right;
    _nextDirection = Direction.right;
    _score = 0;
    _status = GameStatus.playing;
    _lastAteFood = false;
    _generateFood();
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
    // Cegah snake berbelok 180 derajat
    if (_isOppositeDirection(newDirection, _direction)) return;
    _nextDirection = newDirection;
  }

  /// Cek apakah dua arah berlawanan
  bool _isOppositeDirection(Direction dir1, Direction dir2) {
    return (dir1 == Direction.up && dir2 == Direction.down) ||
        (dir1 == Direction.down && dir2 == Direction.up) ||
        (dir1 == Direction.left && dir2 == Direction.right) ||
        (dir1 == Direction.right && dir2 == Direction.left);
  }

  /// Advance the game by one tick.
  ///
  /// Returns `true` when this tick ended the game.
  bool update() {
    if (_status != GameStatus.playing) return false;

    _direction = _nextDirection;

    final Position head = _snake.first;
    final Position newHead = switch (_direction) {
      Direction.up => Position(head.x, head.y - 1),
      Direction.down => Position(head.x, head.y + 1),
      Direction.left => Position(head.x - 1, head.y),
      Direction.right => Position(head.x + 1, head.y),
    };

    // Wall collision
    if (newHead.x < 0 ||
        newHead.x >= gridWidth ||
        newHead.y < 0 ||
        newHead.y >= gridHeight) {
      _status = GameStatus.gameOver;
      return true;
    }

    // Self collision. Note: entering the tail cell counts as a collision even
    // though it is about to be vacated. That matches the previous behaviour and
    // is left unchanged deliberately — see audit note on tail-follow rules.
    if (_occupied.contains(newHead)) {
      _status = GameStatus.gameOver;
      return true;
    }

    final bool willGrow = newHead == _food;

    // Move snake
    _snake.insert(0, newHead);
    _occupied.add(newHead);

    if (willGrow) {
      _score += 10;
      _lastAteFood = true;
      _generateFood();
    } else {
      _lastAteFood = false;
      final removed = _snake.removeLast();
      _occupied.remove(removed);
    }

    return false;
  }

  /// Consume and reset the one-tick ate-food flag
  bool consumeAteFoodFlag() {
    final ate = _lastAteFood;
    _lastAteFood = false;
    return ate;
  }

  /// Place food on a random free cell, or declare a win if the board is full.
  void _generateFood() {
    final int totalCells = gridWidth * gridHeight;
    final int freeCells = totalCells - _snake.length;

    if (freeCells <= 0) {
      _status = GameStatus.win;
      return;
    }

    // Rejection sampling is cheap while the board is mostly empty. Once it is
    // crowded, fall back to picking the Nth free cell directly, which is exact
    // and bounded.
    if (freeCells > totalCells ~/ 4) {
      for (int attempt = 0; attempt < 50; attempt++) {
        final candidate = Position(
          _random.nextInt(gridWidth),
          _random.nextInt(gridHeight),
        );
        if (!_occupied.contains(candidate)) {
          _food = candidate;
          return;
        }
      }
    }

    int target = _random.nextInt(freeCells);
    for (int y = 0; y < gridHeight; y++) {
      for (int x = 0; x < gridWidth; x++) {
        final candidate = Position(x, y);
        if (_occupied.contains(candidate)) continue;
        if (target == 0) {
          _food = candidate;
          return;
        }
        target--;
      }
    }

    // Unreachable while freeCells > 0, but fail safe rather than fail open.
    _status = GameStatus.win;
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
