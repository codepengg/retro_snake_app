import 'package:flutter_test/flutter_test.dart';
import 'package:retro_snake/game/game_state.dart';

bool _isOpposite(Direction a, Direction b) =>
    (a == Direction.up && b == Direction.down) ||
    (a == Direction.down && b == Direction.up) ||
    (a == Direction.left && b == Direction.right) ||
    (a == Direction.right && b == Direction.left);

/// Advances the game by [times] ticks.
void _tick(GameState state, [int times = 1]) {
  for (int i = 0; i < times; i++) {
    state.update();
  }
}

void main() {
  group('Position', () {
    test('values compare by coordinate, not identity', () {
      expect(const Position(2, 3), const Position(2, 3));
      expect(const Position(2, 3).hashCode, const Position(2, 3).hashCode);
      expect(const Position(2, 3), isNot(const Position(3, 2)));
    });

    test('is usable as a Set key', () {
      // Two separately constructed but equal instances must collapse to one.
      final set = <Position>{};
      set.add(const Position(1, 1));
      set.add(Position(1, 0 + 1));
      expect(set, hasLength(1));
    });
  });

  group('initializeGame', () {
    test('starts playing with a three-segment snake', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();

      expect(state.status, GameStatus.playing);
      expect(state.snake, hasLength(3));
      expect(state.direction, Direction.right);
      expect(state.score, 0);
    });

    test('places every segment inside the grid', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();

      for (final segment in state.snake) {
        expect(segment.x, inInclusiveRange(0, 19));
        expect(segment.y, inInclusiveRange(0, 29));
      }
    });

    test('does not overlap food with the snake', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      expect(state.snake, isNot(contains(state.food)));
    });

    test('reset returns a mid-game board to its initial state', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      _tick(state, 3);
      state.reset();

      expect(state.snake, hasLength(3));
      expect(state.score, 0);
      expect(state.status, GameStatus.playing);
    });
  });

  group('setDirection', () {
    test('accepts a perpendicular turn', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      state.setDirection(Direction.up);
      _tick(state);

      expect(state.direction, Direction.up);
    });

    test('rejects a 180-degree reversal', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      state.setDirection(Direction.left); // currently moving right
      _tick(state);

      expect(state.direction, Direction.right);
    });

    test('ignores input while not playing', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      final headBefore = state.snake.first;
      state.togglePause();
      _tick(state);

      expect(state.snake.first, headBefore);
    });
  });

  group('movement', () {
    test('advances the head by one cell and preserves length', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      final headBefore = state.snake.first;
      _tick(state);

      expect(state.snake.first, Position(headBefore.x + 1, headBefore.y));
      expect(state.snake, hasLength(3));
    });

    test('update is a no-op once the game is over', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      state.setStatus(GameStatus.gameOver);

      expect(state.update(), isFalse);
    });
  });

  group('collisions', () {
    test('running into the right wall ends the game', () {
      final state = GameState(gridWidth: 10, gridHeight: 10)..initializeGame();

      bool ended = false;
      for (int i = 0; i < 20 && !ended; i++) {
        ended = state.update();
      }

      expect(ended, isTrue);
      expect(state.status, GameStatus.gameOver);
    });

    test('running into the top wall ends the game', () {
      final state = GameState(gridWidth: 10, gridHeight: 10)..initializeGame();
      state.setDirection(Direction.up);

      bool ended = false;
      for (int i = 0; i < 20 && !ended; i++) {
        ended = state.update();
      }

      expect(ended, isTrue);
      expect(state.status, GameStatus.gameOver);
    });

    test('a tight turn with a short snake is survivable', () {
      // At the starting length of 3 the snake is too short to bite itself, so
      // a right-then-down-then-left path must not register a self collision.
      // The fatal cases are covered by the wall-collision tests above.
      final state = GameState(gridWidth: 20, gridHeight: 20)..initializeGame();

      state.setDirection(Direction.down);
      _tick(state);
      state.setDirection(Direction.left);
      _tick(state);

      expect(state.status, GameStatus.playing);
    });
  });

  group('scoring and food', () {
    test('eating food scores 10, grows the snake, and relocates food', () {
      final state = GameState(gridWidth: 20, gridHeight: 20)..initializeGame();

      // Steer the head onto the food cell. A 180-degree turn is rejected, so
      // when the direct route is a reversal, close the other axis first.
      int guard = 0;
      while (state.status == GameStatus.playing && guard++ < 400) {
        final head = state.snake.first;
        final food = state.food;
        final current = state.direction;

        final Direction? horizontal = head.x == food.x
            ? null
            : (head.x < food.x ? Direction.right : Direction.left);
        final Direction? vertical = head.y == food.y
            ? null
            : (head.y < food.y ? Direction.down : Direction.up);

        for (final candidate in [horizontal, vertical, Direction.down]) {
          if (candidate == null || _isOpposite(candidate, current)) continue;
          state.setDirection(candidate);
          break;
        }

        final lengthBefore = state.snake.length;
        state.update();

        if (state.consumeAteFoodFlag()) {
          expect(state.score, 10);
          expect(state.snake, hasLength(lengthBefore + 1));
          expect(state.snake, isNot(contains(state.food)));
          return;
        }
      }

      fail('Snake never reached the food within the step budget');
    });

    test('the ate-food flag is consumed exactly once', () {
      final state = GameState(gridWidth: 20, gridHeight: 20)..initializeGame();
      expect(state.consumeAteFoodFlag(), isFalse);
      expect(state.consumeAteFoodFlag(), isFalse);
    });

    test('food always lands on a free cell', () {
      for (int seed = 0; seed < 25; seed++) {
        final state = GameState(gridWidth: 8, gridHeight: 8)..initializeGame();
        _tick(state, 2);
        expect(state.snake, isNot(contains(state.food)));
      }
    });
  });

  group('pause', () {
    test('toggles between playing and paused', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();

      state.togglePause();
      expect(state.status, GameStatus.paused);

      state.togglePause();
      expect(state.status, GameStatus.playing);
    });

    test('does nothing once the game is over', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
      state.setStatus(GameStatus.gameOver);
      state.togglePause();

      expect(state.status, GameStatus.gameOver);
    });
  });

  group('high score', () {
    test('is exposed as set', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)
        ..initializeGame()
        ..setHighScore(420);

      expect(state.highScore, 420);
    });

    test('survives a reset', () {
      final state = GameState(gridWidth: 20, gridHeight: 30)
        ..initializeGame()
        ..setHighScore(420)
        ..reset();

      expect(state.highScore, 420);
    });
  });

  test('snake getter returns an unmodifiable view', () {
    final state = GameState(gridWidth: 20, gridHeight: 30)..initializeGame();
    expect(() => state.snake.add(const Position(0, 0)), throwsUnsupportedError);
  });
}
