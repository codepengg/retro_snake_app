import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:retro_snake/main.dart';
import 'package:retro_snake/ui/app_colors.dart';
import 'package:retro_snake/ads/ad_manager.dart';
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
  int _highScore = 0;
  Timer? _gameTimer;
  late AnimationController _glitchController;
  late Animation<double> _glitchAnimation;

  /// Guards against the end-of-game sequence running more than once.
  bool _isEnding = false;

  // Audio player untuk sound effects
  late AudioPlayer _audioPlayer;
  late AudioPlayer _bgAudioPlayer;

  // Focus node untuk keyboard input
  final FocusNode _focusNode = FocusNode();

  /// Delays the transition to the game over screen so the death animation and
  /// crash sound can play out.
  Timer? _glitchEffectTimer;

  // Durasi game loop (semakin cepat = semakin sulit)
  static const Duration _gameDuration = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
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
      if (mounted) _focusNode.requestFocus();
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

    _glitchController.stop();
    _glitchController.dispose();

    // Fire-and-forget: dispose() is synchronous but the players are async.
    unawaited(_audioPlayer.dispose());
    unawaited(_bgAudioPlayer.dispose());

    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final gameState = _gameState;

    switch (state) {
      case AppLifecycleState.resumed:
        // Deliberately does NOT auto-resume the game: the player is not
        // necessarily looking at the screen yet, and resuming a snake mid-move
        // without consent loses runs. They press RESUME when ready.
        if (gameState?.status == GameStatus.playing) {
          _playBackgroundMusic();
        }
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _bgAudioPlayer.stop();
        if (gameState != null && gameState.status == GameStatus.playing) {
          gameState.togglePause();
          if (mounted) setState(() {});
        }
    }
  }

  /// Load high score dari SharedPreferences
  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    final highScore = prefs.getInt('high_score') ?? 0;
    if (!mounted) return;
    setState(() {
      _highScore = highScore;
      // May be null on the first frame; [build] applies it on creation.
      _gameState?.setHighScore(highScore);
    });
  }

  /// Handle keyboard events
  void _handleKeyboardEvent(KeyEvent event) {
    final gameState = _gameState;
    if (event is! KeyDownEvent || gameState == null) return;

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
        gameState.setDirection(Direction.up);
      case LogicalKeyboardKey.arrowDown:
        gameState.setDirection(Direction.down);
      case LogicalKeyboardKey.arrowLeft:
        gameState.setDirection(Direction.left);
      case LogicalKeyboardKey.arrowRight:
        gameState.setDirection(Direction.right);
      case LogicalKeyboardKey.space:
        if (gameState.status == GameStatus.playing ||
            gameState.status == GameStatus.paused) {
          _togglePause();
        }
    }
  }

  /// Start game loop timer
  void _startGameLoop() {
    // Cancel any existing timer to prevent multiple concurrent loops
    _gameTimer?.cancel();

    _gameTimer = Timer.periodic(_gameDuration, (timer) {
      final gameState = _gameState;
      if (gameState == null || gameState.status != GameStatus.playing) return;

      final bool gameOver = gameState.update();

      if (gameState.status == GameStatus.win) {
        _endGame(isWin: true);
      } else if (gameOver) {
        _endGame(isWin: false);
      } else if (gameState.consumeAteFoodFlag()) {
        _playEatSound();
      }

      if (mounted) setState(() {});
    });
  }

  /// Run the end-of-game sequence, then hand off to the game over screen.
  ///
  /// The delay is what lets the crash sound and the glitch animation actually
  /// play — navigating immediately would cut both off.
  void _endGame({required bool isWin}) {
    if (_isEnding) return;
    _isEnding = true;

    _gameTimer?.cancel();
    _bgAudioPlayer.stop();

    if (!isWin) {
      _playCrashSound();
      _glitchController.repeat(reverse: true);
    }

    _glitchEffectTimer = Timer(
      Duration(seconds: isWin ? 1 : 2),
      () async => await _goToGameOver(isWin: isWin),
    );
  }

  /// Play eat sound effect
  Future<void> _playEatSound() async {
    try {
      await _audioPlayer.play(AssetSource('sounds/eating-sound-effect.mp3'));
    } catch (e) {
      debugPrint('Eat sound failed: $e');
    }
  }

  /// Play crash sound effect
  Future<void> _playCrashSound() async {
    try {
      await _audioPlayer.play(
        AssetSource('sounds/crash-wall-sound-effect.mp3'),
      );
    } catch (e) {
      debugPrint('Crash sound failed: $e');
    }
  }

  /// Play background music during gameplay
  Future<void> _playBackgroundMusic() async {
    try {
      if (_bgAudioPlayer.state == PlayerState.playing) return;

      await _bgAudioPlayer.setReleaseMode(ReleaseMode.loop);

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
    const double sensitivity = 50;
    final double dx = details.velocity.pixelsPerSecond.dx;
    final double dy = details.velocity.pixelsPerSecond.dy;

    final gameState = _gameState;
    if (gameState == null) return;

    if (dx.abs() > dy.abs()) {
      if (dx > sensitivity) {
        gameState.setDirection(Direction.right);
      } else if (dx < -sensitivity) {
        gameState.setDirection(Direction.left);
      }
    } else {
      if (dy > sensitivity) {
        gameState.setDirection(Direction.down);
      } else if (dy < -sensitivity) {
        gameState.setDirection(Direction.up);
      }
    }
  }

  /// Pause/Resume game
  void _togglePause() {
    final gameState = _gameState;
    if (gameState == null) return;

    gameState.togglePause();
    if (gameState.status == GameStatus.playing) {
      _playBackgroundMusic();
    } else {
      _bgAudioPlayer.stop();
    }
    setState(() {});
  }

  /// Navigate to game over screen.
  ///
  /// The high score is intentionally NOT persisted here — [GameOverScreen] owns
  /// that, so it can still tell whether this run beat the previous best.
  Future<void> _goToGameOver({required bool isWin}) async {
    if (!mounted) return;

    await AdManager.showInterstitialAd();

    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(
      Routes.gameOver,
      arguments: {'score': _gameState?.score ?? 0, 'isWin': isWin},
    );
  }

  /// Build game state button that changes based on current game status
  Widget _buildGameStateButton() {
    const double buttonHeight = 48.0;
    final status = _gameState?.status;

    // While the death animation plays out, keep the slot occupied so the layout
    // does not jump. Navigation is driven by [_endGame], not by build().
    if (status == GameStatus.gameOver || status == GameStatus.win) {
      return const SizedBox(height: buttonHeight);
    }

    if (status == GameStatus.playing || status == GameStatus.paused) {
      final isPaused = status == GameStatus.paused;
      return Semantics(
        button: true,
        label: isPaused ? 'Resume game' : 'Pause game',
        child: ElevatedButton(
          onPressed: _togglePause,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.tertiary,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            minimumSize: const Size(240, buttonHeight),
          ),
          child: Text(
            isPaused ? 'RESUME' : 'PAUSE',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }

    return const SizedBox(height: buttonHeight);
  }

  /// Info swipe untuk kontrol
  Widget _buildSwipeInfo() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 24.w),
      child: Text(
        'Geser layar ke atas/bawah/kiri/kanan untuk mengontrol ular.\n'
        'Makan makanan, hindari tabrakan dinding dan tubuh sendiri.',
        style: TextStyle(
          fontSize: 10.sp,
          color: AppColors.textDim,
          height: 1.5,
        ),
        textAlign: TextAlign.center,
        // Pairs with the Flexible wrapper: degrade gracefully rather than
        // painting an overflow banner if the text still does not fit.
        overflow: TextOverflow.fade,
      ),
    );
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
              final mediaQuery = MediaQuery.of(context);
              final double screenWidth = mediaQuery.size.width;
              final double screenHeight = mediaQuery.size.height;
              final double horizontalMargin = 24.w;
              final double verticalMargin = 32.h;
              final double headerHeight = 80.h;
              // Reserves the pause button (48) plus the wrapped instruction
              // text. 100.h under-reserved and overflowed the bottom Column by
              // ~39px on a 1080x2400 device; the text wraps to four lines at
              // this width. The Flexible below is the structural backstop for
              // devices where it wraps differently still.
              final double infoHeight = 148.h;
              final double availableWidth = screenWidth - horizontalMargin * 2;
              final double availableHeight =
                  screenHeight -
                  mediaQuery.padding.top -
                  mediaQuery.padding.bottom -
                  verticalMargin * 2 -
                  headerHeight -
                  infoHeight;

              // Dinamis: gridWidth tetap, gridHeight mengikuti device
              const int gridWidth = 20;
              final double cellSizeW = availableWidth / gridWidth;
              final double cellSizeH = availableHeight / _gridHeight;
              final double cellSize = cellSizeW < cellSizeH
                  ? cellSizeW
                  : cellSizeH;
              final int gridHeight = (availableHeight / cellSize).floor().clamp(
                20,
                50,
              );

              final double gameWidth = gridWidth * cellSize;
              final double gameHeight = gridHeight * cellSize;

              // Inisialisasi GameState dengan grid dinamis.
              // TODO(retro-snake): move this out of build() — a constraint
              // change mid-run currently resets the game. See audit P1-1.
              if (_gameState == null ||
                  _gridWidth != gridWidth ||
                  _gridHeight != gridHeight) {
                _gridWidth = gridWidth;
                _gridHeight = gridHeight;
                _gameState =
                    GameState(gridWidth: gridWidth, gridHeight: gridHeight)
                      ..initializeGame()
                      ..setHighScore(_highScore);
              }

              return Column(
                children: [
                  _buildHeader(),
                  SizedBox(height: 10.h),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalMargin,
                      vertical: verticalMargin / 2,
                    ),
                    child: Center(
                      child: Container(
                        width: gameWidth,
                        height: gameHeight,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.5),
                            width: 2.w,
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: ClipRect(
                          child: SizedBox(
                            width: gameWidth,
                            height: gameHeight,
                            child: GestureDetector(
                              onPanEnd: _handleSwipe,
                              child: RepaintBoundary(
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
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildGameStateButton(),
                        // Flexible so a device that wraps the instructions to
                        // more lines fades the tail instead of throwing a
                        // RenderFlex overflow.
                        Flexible(child: _buildSwipeInfo()),
                      ],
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
    final score = _gameState?.score ?? 0;
    final highScore = _gameState?.highScore ?? _highScore;

    return Padding(
      padding: EdgeInsets.all(16.w),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildScoreColumn(
            label: 'SCORE',
            value: score,
            color: AppColors.primary,
            alignment: CrossAxisAlignment.start,
          ),
          _buildScoreColumn(
            label: 'HIGH SCORE',
            value: highScore,
            color: AppColors.secondary,
            alignment: CrossAxisAlignment.end,
          ),
        ],
      ),
    );
  }

  Widget _buildScoreColumn({
    required String label,
    required int value,
    required Color color,
    required CrossAxisAlignment alignment,
  }) {
    final formatted = value.toString().padLeft(6, '0');
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: alignment,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              color: color.withValues(alpha: 0.8),
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            formatted,
            style: TextStyle(fontSize: 16.sp, color: color),
          ),
        ],
      ),
    );
  }
}
