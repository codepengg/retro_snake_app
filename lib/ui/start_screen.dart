import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';

/// Start Screen dengan animasi retro dan efek glitch/CRT
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AudioPlayer _audioPlayer;

  late AnimationController _glitchController;
  late AnimationController _pulseController;
  late AnimationController _scanLineController;

  late Animation<double> _glitchAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scanLineAnimation;

  int _highScore = 0;
  Timer? _glitchTimer;
  late ScrollController _scrollController;
  
  // Random instance for glitch overlay with dynamic seeding
  late Random _glitchRandom;

  // Responsive breakpoints
  bool get isSmallScreen => MediaQuery.of(context).size.width < 400;
  bool get isMediumScreen =>
      MediaQuery.of(context).size.width >= 400 &&
      MediaQuery.of(context).size.width < 800;
  bool get isLargeScreen => MediaQuery.of(context).size.width >= 800;
  bool get isLandscape =>
      MediaQuery.of(context).orientation == Orientation.landscape;

  double get screenWidth => MediaQuery.of(context).size.width;
  double get screenHeight => MediaQuery.of(context).size.height;
  double get safeAreaHeight =>
      screenHeight -
      MediaQuery.of(context).padding.top -
      MediaQuery.of(context).padding.bottom;

  // Responsive dimensions
  double get titleFontSize {
    if (isSmallScreen) return screenWidth * 0.08;
    if (isMediumScreen) return screenWidth * 0.07;
    return screenWidth * 0.06;
  }

  double get subtitleFontSize {
    if (isSmallScreen) return screenWidth * 0.025;
    if (isMediumScreen) return screenWidth * 0.022;
    return screenWidth * 0.02;
  }

  double get buttonFontSize {
    if (isSmallScreen) return screenWidth * 0.03;
    if (isMediumScreen) return screenWidth * 0.025;
    return screenWidth * 0.022;
  }

  double get verticalSpacing => safeAreaHeight * (isLandscape ? 0.02 : 0.03);
  double get buttonSpacing => safeAreaHeight * (isLandscape ? 0.015 : 0.025);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _scrollController = ScrollController();
    
    // Initialize glitch random with current time for varied patterns
    _glitchRandom = Random(DateTime.now().millisecondsSinceEpoch);

    // Setup animations
    _setupAnimations();

    // Load high score
    _loadHighScore();

    // Start random glitch effects
    _startGlitchTimer();
    // Inisialisasi audio player untuk efek dan backsound
    _audioPlayer = AudioPlayer();
    _playStartScreenSound();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _glitchController.dispose();
    _pulseController.dispose();
    _scanLineController.dispose();
    _glitchTimer?.cancel();
    _scrollController.dispose();
    debugPrint('Stopping start screen sound effect');
    _audioPlayer.stop();
    _audioPlayer.dispose();
    debugPrint('Stopping start screen background music');
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      debugPrint('App is not active, stopping audio players');
      _audioPlayer.stop();
      _audioPlayer.dispose();
    }
    if (state == AppLifecycleState.resumed) {
      debugPrint('App resumed, optionally restart background music');
      _playStartScreenSound();
      // Uncomment below if you want to auto-resume background music
      // _playBackgroundMusic();
    }
  }

  Future<void> _playStartScreenSound() async {
    try {
      await _audioPlayer.stop();
      debugPrint('Playing start screen sound effect');
      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      await _audioPlayer.play(
        AssetSource('sounds/start-screen-sound-effect.mp3'),
      );
    } catch (e) {
      debugPrint('Start screen sound effect not found');
    }
  }

  void _setupAnimations() {
    // Glitch animation untuk efek error CRT
    _glitchController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _glitchAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _glitchController, curve: Curves.easeInOut),
    );

    // Pulse animation untuk tombol
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);

    // Scan line animation untuk efek CRT
    _scanLineController = AnimationController(
      duration: const Duration(seconds: 3),
      vsync: this,
    );
    _scanLineAnimation = Tween<double>(begin: -0.1, end: 1.1).animate(
      CurvedAnimation(parent: _scanLineController, curve: Curves.linear),
    );
    _scanLineController.repeat();
  }

  void _startGlitchTimer() {
    _glitchTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (mounted && Random().nextDouble() < 0.7) {
        // Re-seed glitch random for varied visual patterns on each glitch
        _glitchRandom = Random(DateTime.now().millisecondsSinceEpoch);
        _glitchController.forward().then((_) {
          _glitchController.reverse();
        });
      }
    });
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    final highScore = prefs.getInt('high_score') ?? 0;
    if (mounted) {
      setState(() {
        _highScore = highScore;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: Stack(
        children: [
          // Background dengan scan lines
          _buildScanLineEffect(),

          // Main content
          SafeArea(
            child: SizedBox(
              width: double.infinity,
              height: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (isLandscape && !isSmallScreen) {
                    // Landscape layout untuk tablet dan desktop
                    return _buildLandscapeLayout();
                  } else {
                    // Portrait layout atau small screens
                    return _buildPortraitLayout();
                  }
                },
              ),
            ),
          ),

          // Glitch overlay
          _buildGlitchOverlay(),
        ],
      ),
    );
  }

  Widget _buildPortraitLayout() {
    return Center(
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: false,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.05,
            vertical: verticalSpacing,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: safeAreaHeight - (verticalSpacing * 2),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top section - Title and subtitle
                Column(
                  children: [
                    _buildGlitchTitle(),
                    SizedBox(height: verticalSpacing * 1.5),
                    _buildSubtitle(),
                  ],
                ),

                // Middle section - Menu buttons
                Padding(
                  padding: EdgeInsets.symmetric(vertical: verticalSpacing * 3),
                  child: _buildMenuButtons(),
                ),

                // Bottom section - High score and credits
                _buildBottomInfo(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLandscapeLayout() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: screenWidth * 0.08,
          vertical: verticalSpacing,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left side - Title and subtitle
            Expanded(
              flex: 5,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildGlitchTitle(),
                  SizedBox(height: verticalSpacing * 1.5),
                  _buildSubtitle(),
                  SizedBox(height: verticalSpacing * 2),
                  _buildBottomInfo(),
                ],
              ),
            ),

            SizedBox(width: screenWidth * 0.05),

            // Right side - Menu buttons
            Expanded(
              flex: 4,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [_buildMenuButtons()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanLineEffect() {
    return AnimatedBuilder(
      animation: _scanLineAnimation,
      builder: (context, child) {
        return CustomPaint(
          size: MediaQuery.of(context).size,
          painter: ScanLinePainter(_scanLineAnimation.value),
        );
      },
    );
  }

  Widget _buildGlitchTitle() {
    return AnimatedBuilder(
      animation: _glitchAnimation,
      builder: (context, child) {
        return Stack(
          children: [
            // Shadow layers untuk efek depth
            if (_glitchAnimation.value > 0.5)
              Transform.translate(
                offset: Offset(
                  2 * _glitchAnimation.value,
                  1 * _glitchAnimation.value,
                ),
                child: _buildTitleText(Colors.red.withOpacity(0.7)),
              ),

            if (_glitchAnimation.value > 0.3)
              Transform.translate(
                offset: Offset(
                  -1 * _glitchAnimation.value,
                  -1 * _glitchAnimation.value,
                ),
                child: _buildTitleText(Colors.blue.withOpacity(0.7)),
              ),

            // Main title
            Transform.translate(
              offset: Offset(
                (Random().nextDouble() - 0.5) * 4 * _glitchAnimation.value,
                (Random().nextDouble() - 0.5) * 2 * _glitchAnimation.value,
              ),
              child: _buildTitleText(const Color(0xFF00FF41)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitleText(Color color) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        colors: [color, color.withOpacity(0.8), color],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(bounds),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'RETRO\nSNAKE',
          textAlign: isLandscape ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: titleFontSize.clamp(24.0, 64.0),
            fontWeight: FontWeight.bold,
            color: Colors.white,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle() {
    final letterSpacing = isSmallScreen ? 1.0 : 2.0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'A CLASSIC ARCADE EXPERIENCE',
          textAlign: isLandscape ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: subtitleFontSize.clamp(8.0, 16.0),
            color: const Color(0xFF00BFFF).withOpacity(0.8),
            letterSpacing: letterSpacing,
            fontWeight: FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuButtons() {
    final buttons = [
      {
        'text': 'START GAME',
        'color': const Color(0xFF00FF41),
        'onPressed': () async {
          await _stopAndDisposeAudioPlayer();
          if (!mounted) return;
          Navigator.pushNamed(context, '/game');
        },
        'isPrimary': true,
      },
      {
        'text': 'HOW TO PLAY',
        'color': const Color(0xFF00BFFF),
        'onPressed': () => _showHowToPlayDialog(),
        'isPrimary': false,
      },
      {
        'text': 'HIGH SCORES',
        'color': const Color(0xFFBF00FF),
        'onPressed': () => _showHighScoresDialog(),
        'isPrimary': false,
      },
      // {
      //   'text': 'SETTINGS',
      //   'color': const Color(0xFF00BFFF),
      //   'onPressed': () => _showSettingsDialog(),
      //   'isPrimary': false,
      // },
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: buttons.map((buttonData) {
        final widget = buttonData['isPrimary'] == true
            ? AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _pulseAnimation.value,
                    child: _buildRetroButton(
                      text: buttonData['text'] as String,
                      color: buttonData['color'] as Color,
                      onPressed: buttonData['onPressed'] as VoidCallback,
                    ),
                  );
                },
              )
            : _buildRetroButton(
                text: buttonData['text'] as String,
                color: buttonData['color'] as Color,
                onPressed: buttonData['onPressed'] as VoidCallback,
              );

        return Padding(
          padding: EdgeInsets.only(bottom: buttonSpacing),
          child: widget,
        );
      }).toList(),
    );
  }

  void _showHowToPlayDialog() {
    final dialogTitleSize = (buttonFontSize * 1.1).clamp(12.0, 20.0);
    final dialogContentSize = (buttonFontSize * 0.9).clamp(10.0, 16.0);
    final dialogSubtextSize = (buttonFontSize * 0.7).clamp(8.0, 12.0);
    final dialogButtonSize = (buttonFontSize * 0.8).clamp(10.0, 14.0);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        contentPadding: EdgeInsets.all(screenWidth * 0.05),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'HOW TO PLAY',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: dialogTitleSize,
              color: const Color(0xFF00BFFF),
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Geser layar ke atas/bawah/kiri/kanan untuk mengontrol ular.\nMakan makanan, hindari tabrakan dinding dan tubuh sendiri.',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogContentSize,
                  color: Colors.white,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
            SizedBox(height: verticalSpacing),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Gunakan keyboard panah (PC) atau swipe (HP) untuk kontrol.\nTekan SPACE untuk pause/resume.',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogSubtextSize,
                  color: Colors.white.withOpacity(0.6),
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'CLOSE',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogButtonSize,
                  color: const Color(0xFF00FF41),
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRetroButton({
    required String text,
    required Color color,
    required VoidCallback onPressed,
  }) {
    final horizontalPadding = screenWidth * 0.06;
    final verticalPadding = safeAreaHeight * 0.02;
    final maxWidth = isLandscape ? screenWidth * 0.3 : screenWidth * 0.8;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxWidth: maxWidth.clamp(200.0, 400.0),
        minHeight: 48.0, // Minimum touch target
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(4),
          splashColor: color.withOpacity(0.2),
          highlightColor: color.withOpacity(0.1),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding.clamp(16.0, 40.0),
              vertical: verticalPadding.clamp(12.0, 20.0),
            ),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 2),
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 10,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: buttonFontSize.clamp(10.0, 18.0),
                    color: color,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomInfo() {
    final highScoreFontSize = (buttonFontSize * 0.8).clamp(8.0, 14.0);
    final creditsFontSize = (buttonFontSize * 0.6).clamp(6.0, 10.0);

    return Column(
      crossAxisAlignment: isLandscape
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        if (_highScore > 0)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'HIGH SCORE: ${_highScore.toString().padLeft(6, '0')}',
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: highScoreFontSize,
                color: const Color(0xFFBF00FF).withOpacity(0.8),
                fontWeight: FontWeight.normal,
              ),
            ),
          ),

        SizedBox(height: verticalSpacing),

        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '© 2025 RETRO SNAKE\nPowered by Pengg',
            textAlign: isLandscape ? TextAlign.left : TextAlign.center,
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: creditsFontSize,
              color: Colors.white.withOpacity(0.4),
              height: 1.5,
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlitchOverlay() {
    return AnimatedBuilder(
      animation: _glitchAnimation,
      builder: (context, child) {
        if (_glitchAnimation.value == 0) return const SizedBox();

        return Stack(
          children: [
            // Random glitch rectangles with dynamic seeding
            ...List.generate(5, (index) {
              return Positioned(
                left: _glitchRandom.nextDouble() * MediaQuery.of(context).size.width,
                top: _glitchRandom.nextDouble() * MediaQuery.of(context).size.height,
                child: Container(
                  width: _glitchRandom.nextDouble() * 200 + 50,
                  height: _glitchRandom.nextDouble() * 10 + 2,
                  color:
                      [Colors.red, Colors.blue, Colors.green][_glitchRandom.nextInt(3)]
                          .withOpacity(0.5 * _glitchAnimation.value),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  void _showHighScoresDialog() {
    final dialogTitleSize = (buttonFontSize * 1.1).clamp(12.0, 20.0);
    final dialogContentSize = (buttonFontSize * 0.9).clamp(10.0, 16.0);
    final dialogSubtextSize = (buttonFontSize * 0.7).clamp(8.0, 12.0);
    final dialogButtonSize = (buttonFontSize * 0.8).clamp(10.0, 14.0);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        contentPadding: EdgeInsets.all(screenWidth * 0.05),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'HIGH SCORES',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: dialogTitleSize,
              color: const Color(0xFFBF00FF),
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '1. ${_highScore.toString().padLeft(6, '0')}',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogContentSize,
                  color: Colors.white,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
            SizedBox(height: verticalSpacing),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'More high scores\ncoming soon!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogSubtextSize,
                  color: Colors.white.withOpacity(0.6),
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'CLOSE',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogButtonSize,
                  color: const Color(0xFF00FF41),
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSettingsDialog() {
    final dialogTitleSize = (buttonFontSize * 1.1).clamp(12.0, 20.0);
    final dialogContentSize = (buttonFontSize * 0.9).clamp(10.0, 16.0);
    final dialogSubtextSize = (buttonFontSize * 0.7).clamp(8.0, 12.0);
    final dialogButtonSize = (buttonFontSize * 0.8).clamp(10.0, 14.0);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        contentPadding: EdgeInsets.all(screenWidth * 0.05),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'SETTINGS',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: dialogTitleSize,
              color: const Color(0xFF00BFFF),
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Sound: ON\nDifficulty: NORMAL\nControls: ARROWS',
                textAlign: TextAlign.left,
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogContentSize,
                  color: Colors.white,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
            SizedBox(height: verticalSpacing * 1.5),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Settings will be\nadded in future updates!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: dialogSubtextSize,
                    color: Colors.white.withOpacity(0.6),
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'CLOSE',
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: dialogButtonSize,
                  color: const Color(0xFF00FF41),
                  fontWeight: FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _stopAndDisposeAudioPlayer() async {
    debugPrint('Stopping and disposing audio player');
    await _audioPlayer.stop();
    await _audioPlayer.dispose();
  }
}

/// CustomPainter untuk efek scan line CRT
class ScanLinePainter extends CustomPainter {
  final double progress;

  ScanLinePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint scanPaint = Paint()
      ..color = const Color(0xFF00FF41).withOpacity(0.1)
      ..strokeWidth = 2;

    // Draw moving scan line
    double y = size.height * progress;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), scanPaint);

    // Draw static scan lines
    for (double i = 0; i < size.height; i += 4) {
      canvas.drawLine(
        Offset(0, i),
        Offset(size.width, i),
        Paint()
          ..color = Colors.white.withOpacity(0.02)
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
