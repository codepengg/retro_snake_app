import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:retro_snake/ui/app_colors.dart';
import 'game_state.dart';
import 'snake_painter.dart';

/// Widget utama untuk game Snake dengan kontrol dan game loop
class SnakeGame extends StatefulWidget {
  const SnakeGame({super.key});

  @override
  State<SnakeGame> createState() => _SnakeGameState();
}

class _SnakeGameState extends State<SnakeGame>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  GameState? _gameState;
  int _gridWidth = 20;
  int _gridHeight = 30;
  Timer? _gameTimer;
  late AnimationController _glitchController;
  late Animation<double> _glitchAnimation;

  // Audio player untuk sound effects
  late AudioPlayer _audioPlayer;
  late AudioPlayer _bgAudioPlayer;

  // Focus node untuk keyboard input
  final FocusNode _focusNode = FocusNode();

  // Timer for glitch effect
  Timer? _glitchEffectTimer;

  // Durasi game loop (semakin cepat = semakin sulit)
  static const Duration _gameDuration = Duration(milliseconds: 200);

  // Ukuran cell berdasarkan layar
  // double _cellSize = 20.0; // unused
  /// Build a single arrow button for the D-pad
  Widget _buildArrowButton({
    required IconData icon,
    required Direction direction,
  }) {
    final double btnSize = 56.w.clamp(44.0, 72.0);
    return GestureDetector(
      onTap: () {
        if (_gameState != null &&
            (_gameState!.status == GameStatus.playing ||
                _gameState!.status == GameStatus.paused)) {
          _gameState!.setDirection(direction);
        }
      },
      child: Container(
        width: btnSize,
        height: btnSize,
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: AppColors.primary.withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.15),
              blurRadius: 8,
              spreadRadius: 0,
            ),
          ],
        ),
        child: Icon(
          icon,
          color: AppColors.primary,
          size: (btnSize * 0.5).clamp(20.0, 32.0),
        ),
      ),
    );
  }

  /// Build the directional D-pad controls
  Widget _buildDirectionalPad() {
    final double btnSize = 56.w.clamp(44.0, 72.0);
    final double gap = 4.w.clamp(2.0, 6.0);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // UP button
          _buildArrowButton(
            icon: Icons.arrow_upward_rounded,
            direction: Direction.up,
          ),
          SizedBox(height: gap),
          // LEFT — spacer — RIGHT
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildArrowButton(
                icon: Icons.arrow_back_rounded,
                direction: Direction.left,
              ),
              SizedBox(width: btnSize + gap * 2),
              _buildArrowButton(
                icon: Icons.arrow_forward_rounded,
                direction: Direction.right,
              ),
            ],
          ),
          SizedBox(height: gap),
          // DOWN button
          _buildArrowButton(
            icon: Icons.arrow_downward_rounded,
            direction: Direction.down,
          ),
        ],
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('App resumed, optionally restart background music');
      _playBackgroundMusic();
      _gameState!.togglePause();
      setState(() {});
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      debugPrint('App is not active, stopping audio players');
      _bgAudioPlayer.stop();
      // Pause game jika aplikasi tidak aktif
      if (_gameState != null && _gameState!.status == GameStatus.playing) {
        _gameState!.togglePause();
        setState(() {});
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // GameState akan diinisialisasi di build agar grid dinamis
    WidgetsBinding.instance.addObserver(this);

    // Setup glitch animation untuk game over
    _glitchController = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _glitchAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glitchController, curve: Curves.easeInOut),
    );

    _loadHighScore();
    _startGameLoop();

    // Request focus untuk keyboard input
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      debugPrint('🎯 Focus requested for keyboard input');
    });

    // Listener untuk focus changes
    _focusNode.addListener(() {
      debugPrint(
        '🎯 Focus changed: ${_focusNode.hasFocus ? "FOCUSED" : "UNFOCUSED"}',
      );
    });

    // Inisialisasi audio player untuk background
    _audioPlayer = AudioPlayer();
    _bgAudioPlayer = AudioPlayer();
    _playBackgroundMusic();
  }

  @override
  void dispose() {
    _gameTimer?.cancel();
    _glitchEffectTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    // Stop controller before disposing
    if (mounted) {
      _glitchController.stop();
    }
    _glitchController.dispose();

    // Safely dispose audio players
    try {
      _audioPlayer.dispose();
    } catch (e) {
      debugPrint('Error disposing audio player: $e');
    }

    try {
      _bgAudioPlayer.stop();
      _bgAudioPlayer.dispose();
    } catch (e) {
      debugPrint('Error disposing bg audio player: $e');
    }

    _focusNode.dispose();
    super.dispose();
  }

  /// Load high score dari SharedPreferences
  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    final highScore = prefs.getInt('high_score') ?? 0;
    _gameState?.setHighScore(highScore);
  }

  /// Save high score ke SharedPreferences
  Future<void> _saveHighScore() async {
    if (_gameState != null && _gameState!.score > _gameState!.highScore) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('high_score', _gameState!.score);
      _gameState!.setHighScore(_gameState!.score);
    }
  }

  /// Handle keyboard events
  void _handleKeyboardEvent(KeyEvent event) {
    if (event is KeyDownEvent && _gameState != null) {
      // Log semua key press events untuk debugging
      debugPrint('🎮 Key pressed: ${event.logicalKey}');

      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowUp:
          debugPrint('⬆️ Arrow UP pressed - Moving snake UP');
          _gameState!.setDirection(Direction.up);
          break;
        case LogicalKeyboardKey.arrowDown:
          debugPrint('⬇️ Arrow DOWN pressed - Moving snake DOWN');
          _gameState!.setDirection(Direction.down);
          break;
        case LogicalKeyboardKey.arrowLeft:
          debugPrint('⬅️ Arrow LEFT pressed - Moving snake LEFT');
          _gameState!.setDirection(Direction.left);
          break;
        case LogicalKeyboardKey.arrowRight:
          debugPrint('➡️ Arrow RIGHT pressed - Moving snake RIGHT');
          _gameState!.setDirection(Direction.right);
          break;
        case LogicalKeyboardKey.space:
          debugPrint('⏸️ SPACEBAR pressed - Toggle pause');
          if (_gameState!.status == GameStatus.playing ||
              _gameState!.status == GameStatus.paused) {
            _gameState!.togglePause();
          }
          break;
        default:
          debugPrint('❓ Unhandled key: ${event.logicalKey}');
          break;
      }
    } else if (event is KeyUpEvent) {
      // Log key release events juga untuk debugging lengkap
      debugPrint('🔄 Key released: ${event.logicalKey}');
    }
  }

  /// Start game loop timer
  void _startGameLoop() {
    // Cancel any existing timer to prevent multiple concurrent loops
    _gameTimer?.cancel();

    _gameTimer = Timer.periodic(_gameDuration, (timer) {
      try {
        if (_gameState != null && _gameState!.status == GameStatus.playing) {
          bool gameOver = _gameState!.update();

          // Check for win condition after update
          if (_gameState!.status == GameStatus.win) {
            debugPrint('🏆 You Win! Final score: ${_gameState!.score}');
            _bgAudioPlayer.stop();
            // _bgAudioPlayer.dispose(); // Don't dispose here to prevent errors
            _saveHighScore();

            // Navigate to game over screen with win indicator
            _glitchEffectTimer = Timer(const Duration(seconds: 1), () {
              if (mounted) {
                try {
                  Navigator.of(context).pushReplacementNamed(
                    '/game-over',
                    arguments: {'score': _gameState?.score ?? 0, 'isWin': true},
                  );
                } catch (e) {
                  debugPrint('❌ Navigation error: $e');
                  Navigator.of(context).pushReplacementNamed('/');
                }
              }
            });
          } else if (gameOver) {
            debugPrint('💀 Game Over! Final score: ${_gameState!.score}');
            _bgAudioPlayer.stop();
            // _bgAudioPlayer.dispose(); // Don't dispose here to prevent errors
            _playCrashSound().then((onValue) {
              _saveHighScore();

              // Start glitch effect if widget is still mounted
              if (mounted) {
                _glitchController.repeat(reverse: true);
              }

              // Stop glitch animation and navigate after delay
              _glitchEffectTimer = Timer(const Duration(seconds: 2), () {
                // Check if still mounted before using controller
                if (mounted) {
                  try {
                    _glitchController.stop();
                  } catch (e) {
                    debugPrint('⚠️ Glitch controller already disposed: $e');
                  }

                  try {
                    // Navigate dengan data skor
                    Navigator.of(context).pushReplacementNamed(
                      '/game-over',
                      arguments: {'score': _gameState?.score ?? 0},
                    );
                  } catch (e) {
                    debugPrint('❌ Navigation error: $e');
                    // Fallback: navigasi ke main menu jika game over gagal
                    Navigator.of(context).pushReplacementNamed('/');
                  }
                } else {
                  debugPrint(
                    '⚠️ Widget disposed before glitch timer completed',
                  );
                }
              });
            });
          } else {
            // Cek apakah snake makan makanan
            if (_gameState!.consumeAteFoodFlag()) {
              _playEatSound();
            }
          }

          setState(() {}); // Trigger rebuild untuk update visual
        }
      } catch (e) {
        debugPrint('❌ Game loop error: $e');
        // Stop timer jika terjadi error serius
        timer.cancel();
        _gameTimer?.cancel();
        // Force game over state dengan manual navigation
        try {
          Navigator.of(context).pushReplacementNamed(
            '/game-over',
            arguments: {'score': _gameState?.score ?? 0},
          );
        } catch (navError) {
          debugPrint('❌ Emergency navigation error: $navError');
          Navigator.of(context).pushReplacementNamed('/');
        }
        setState(() {});
      }
    });
  }

  /// Play eat sound effect
  Future<void> _playEatSound() async {
    try {
      debugPrint('🔊 Attempting to play eat sound effect...');
      await _audioPlayer.play(AssetSource('sounds/eating-sound-effect.mp3'));
      debugPrint('✅ Eat sound effect played successfully.');
    } catch (e) {
      debugPrint('❌ Sound not found: eat. Error: $e');
    }
  }

  /// Play crash sound effect
  Future<void> _playCrashSound() async {
    try {
      debugPrint('🔊 Attempting to play crash sound effect...');
      await _audioPlayer.play(
        AssetSource('sounds/crash-wall-sound-effect.mp3'),
      );
      debugPrint('✅ Crash sound effect played successfully.');
    } catch (e) {
      debugPrint('❌ Sound not found: crash. Error: $e');
    }
  }

  /// Play background music during gameplay
  void _playBackgroundMusic() async {
    try {
      // Check if already playing to avoid restarting
      if (_bgAudioPlayer.state == PlayerState.playing) return;

      debugPrint('🔊 Attempting to play background music...');
      await _bgAudioPlayer.setReleaseMode(ReleaseMode.loop);

      // Use resume if paused, otherwise play from start
      if (_bgAudioPlayer.state == PlayerState.paused) {
        await _bgAudioPlayer.resume();
      } else {
        await _bgAudioPlayer.play(
          AssetSource('sounds/playing-sound-effect.mp3'),
        );
      }
    } catch (e) {
      debugPrint('Background music error: $e');
    }
  }

  /// Handle swipe gestures untuk mobile
  void _handleSwipe(DragEndDetails details) {
    final double sensitivity = 50;
    final double primaryVelocity = details.velocity.pixelsPerSecond.dx;
    final double secondaryVelocity = details.velocity.pixelsPerSecond.dy;

    if (_gameState == null) return;
    if (primaryVelocity.abs() > secondaryVelocity.abs()) {
      // Horizontal swipe
      if (primaryVelocity > sensitivity) {
        _gameState!.setDirection(Direction.right);
      } else if (primaryVelocity < -sensitivity) {
        _gameState!.setDirection(Direction.left);
      }
    } else {
      // Vertical swipe
      if (secondaryVelocity > sensitivity) {
        _gameState!.setDirection(Direction.down);
      } else if (secondaryVelocity < -sensitivity) {
        _gameState!.setDirection(Direction.up);
      }
    }
  }

  /// Pause/Resume game
  void _togglePause() {
    _gameState?.togglePause();
    if (_gameState?.status == GameStatus.playing) {
      _playBackgroundMusic();
    } else {
      _bgAudioPlayer.stop();
    }
    setState(() {});
  }

  /// Navigate to game over screen
  void _goToGameOver() {
    Navigator.of(context).pushReplacementNamed(
      '/game-over',
      arguments: {'score': _gameState?.score ?? 0},
    );
  }

  /// Restart the current game
  void _restartGame() {
    _gameState?.reset();
    _playBackgroundMusic(); // Ensure music restarts
    setState(() {});
  }

  /// Build game state button that changes based on current game status
  Widget _buildGameStateButton() {
    // Always maintain the same button size for consistent layout
    const double buttonHeight = 48.0;
    const EdgeInsets buttonPadding = EdgeInsets.symmetric(
      horizontal: 24,
      vertical: 12,
    );

    if (_gameState?.status == GameStatus.gameOver ||
        _gameState?.status == GameStatus.win) {
      // Redirect to game over screen immediately
      debugPrint(
        '🎮 Game ended (${_gameState?.status}) - redirecting to game over screen immediately',
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        debugPrint(
          '🎮 Post-frame callback executing - navigating to game over',
        );
        _goToGameOver();
      });

      // Show temporary restart button while redirecting
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Restart button
          ElevatedButton(
            onPressed: _restartGame,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              padding: buttonPadding,
              minimumSize: const Size(240, buttonHeight), // Full width
            ),
            child: const Text(
              'RESTART',
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
        ],
      );
    } else if (_gameState?.status == GameStatus.playing ||
        _gameState?.status == GameStatus.paused) {
      // Pause/Resume button - same size as game over buttons
      return ElevatedButton(
        onPressed: _togglePause,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.tertiary,
          foregroundColor: Colors.black,
          padding: buttonPadding,
          minimumSize: const Size(
            240,
            buttonHeight,
          ), // Full width to match the two game over buttons
        ),
        child: Text(
          _gameState?.status == GameStatus.paused ? 'RESUME' : 'PAUSE',
          style: const TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: 12,
            fontWeight: FontWeight.normal,
          ),
        ),
      );
    } else {
      // Fallback - empty container with same height to maintain layout
      return SizedBox(height: buttonHeight);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyboardEvent,
      autofocus: true,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double screenWidth = MediaQuery.of(context).size.width;
              final double screenHeight = MediaQuery.of(context).size.height;
              final double horizontalMargin = 24.w;
              final double verticalMargin = 32.h;
              final double headerHeight = 80.h;
              final double infoHeight =
                  260.h; // Accommodate D-pad + pause button
              final double availableWidth = screenWidth - horizontalMargin * 2;
              final double availableHeight =
                  screenHeight -
                  MediaQuery.of(context).padding.top -
                  MediaQuery.of(context).padding.bottom -
                  verticalMargin * 2 -
                  headerHeight -
                  infoHeight;

              // Dinamis: gridWidth tetap, gridHeight mengikuti device
              int gridWidth = 20;
              double cellSizeW = availableWidth / gridWidth;
              double cellSizeH = availableHeight / _gridHeight;
              double cellSize = cellSizeW < cellSizeH ? cellSizeW : cellSizeH;
              int gridHeight = (availableHeight / cellSize).floor();

              // Clamp gridHeight to valid range
              gridHeight = gridHeight.clamp(20, 50);

              double gameWidth = gridWidth * cellSize;
              double gameHeight = gridHeight * cellSize;

              // Inisialisasi GameState dengan grid dinamis
              if (_gameState == null ||
                  _gridWidth != gridWidth ||
                  _gridHeight != gridHeight) {
                _gridWidth = gridWidth;
                _gridHeight = gridHeight;
                _gameState = GameState(
                  gridWidth: gridWidth,
                  gridHeight: gridHeight,
                );
                _gameState!.initializeGame();
              }

              return Column(
                children: [
                  _buildHeader(),
                  SizedBox(height: 10.h),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalMargin,
                      vertical: verticalMargin / 2, // Reduced vertical margin
                    ),
                    child: Center(
                      child: Container(
                        width: gameWidth,
                        height: gameHeight,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.primary.withOpacity(0.5),
                            width: 2.w,
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.1),
                              blurRadius: 10,
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: ClipRect(
                          child: SizedBox(
                            width: gameWidth,
                            height: gameHeight,
                            child: GestureDetector(
                              onPanUpdate:
                                  (
                                    details,
                                  ) {}, // Consume update to prevent scroll
                              onPanEnd: _handleSwipe,
                              child: CustomPaint(
                                size: Size(gameWidth, gameHeight),
                                painter: SnakePainter(
                                  gameState: _gameState!,
                                  glitchAnimation: _glitchAnimation,
                                  cellSize: cellSize,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(height: 8.h),
                          _buildGameStateButton(),
                          if (_gameState?.status == GameStatus.playing ||
                              _gameState?.status == GameStatus.paused)
                            _buildDirectionalPad(),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: EdgeInsets.all(16.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SCORE',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 12.sp,
                  color: AppColors.primary.withOpacity(0.8),
                  fontWeight: FontWeight.normal,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                '${_gameState?.score.toString().padLeft(6, '0') ?? '000000'}',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: AppColors.primary,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'HIGH SCORE',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 12.sp,
                  color: AppColors.secondary.withOpacity(0.8),
                  fontWeight: FontWeight.normal,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                '${_gameState?.highScore.toString().padLeft(6, '0') ?? '000000'}',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 16.sp,
                  color: AppColors.secondary,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Build individual control button
}
