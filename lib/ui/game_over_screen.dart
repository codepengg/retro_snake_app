import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Game Over Screen dengan animasi retro dan informasi skor
class GameOverScreen extends StatefulWidget {
  final int? finalScore;
  
  const GameOverScreen({super.key, this.finalScore});

  @override
  State<GameOverScreen> createState() => _GameOverScreenState();
}

class _GameOverScreenState extends State<GameOverScreen>
    with TickerProviderStateMixin {
  
  late AnimationController _fadeController;
  late AnimationController _glitchController;
  late AnimationController _pulseController;
  
  late Animation<double> _fadeAnimation;
  late Animation<double> _glitchAnimation;
  late Animation<double> _pulseAnimation;
  
  int _currentScore = 0;
  int _highScore = 0;
  bool _isNewHighScore = false;
  Timer? _glitchTimer;
  bool _hasInitialized = false;
  late ScrollController _scrollController;
  
  // Countdown for auto-return to main menu
  int _menuCountdown = 10; // 10 second countdown
  Timer? _menuCountdownTimer;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _setupAnimations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    if (!_hasInitialized) {
      // Get scores from arguments or use default
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      _currentScore = args?['score'] ?? widget.finalScore ?? 0;
      
      _loadHighScore();
      _hasInitialized = true;
    }
  }

  @override
  void dispose() {
    // Cancel timers first
    _glitchTimer?.cancel();
    _menuCountdownTimer?.cancel();
    
    // Stop all controllers before disposing
    _fadeController.stop();
    _glitchController.stop();
    _pulseController.stop();
    
    // Now safely dispose controllers
    _fadeController.dispose();
    _glitchController.dispose();
    _pulseController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _setupAnimations() {
    // Fade in animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    ));

    // Glitch animation
    _glitchController = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _glitchAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _glitchController,
      curve: Curves.easeInOut,
    ));

    // Pulse animation untuk tombol
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Start animations
    _fadeController.forward();
    _pulseController.repeat(reverse: true);
    
    // Start periodic glitch effect
    _startGlitchTimer();
    
    // Start countdown for auto-return to menu
    _startMenuCountdown();
  }

  void _startGlitchTimer() {
    _glitchTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (mounted && Random().nextDouble() < 0.8) {
        try {
          _glitchController.forward().then((_) {
            // Check mounted state before reverse
            if (mounted) {
              _glitchController.reverse();
            }
          });
        } catch (e) {
          // If controller is disposed, cancel the timer
          debugPrint('Glitch controller error: $e');
          timer.cancel();
        }
      } else if (!mounted) {
        // Cancel timer if widget is unmounted
        timer.cancel();
      }
    });
  }

  void _startMenuCountdown() {
    debugPrint('⏰ Starting menu countdown from $_menuCountdown seconds');
    
    _menuCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _menuCountdown--;
        });
        
        debugPrint('⏰ Countdown: $_menuCountdown seconds remaining');
        
        if (_menuCountdown <= 0) {
          debugPrint('⏰ Countdown finished - returning to main menu');
          timer.cancel();
          _menuCountdownTimer = null;
          if (mounted) {
            Navigator.pushReplacementNamed(context, '/');
          }
        }
      } else {
        timer.cancel();
      }
    });
  }

  void _cancelCountdown() {
    _menuCountdownTimer?.cancel();
    _menuCountdownTimer = null;
    debugPrint('⏰ Countdown cancelled');
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    final savedHighScore = prefs.getInt('high_score') ?? 0;
    
    if (mounted) {
      setState(() {
        _highScore = savedHighScore;
        _isNewHighScore = _currentScore > savedHighScore;
      });
      
      // Save new high score if applicable
      if (_isNewHighScore) {
        await prefs.setInt('high_score', _currentScore);
        _highScore = _currentScore;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: Stack(
        children: [
          // Background scan lines
          _buildScanLines(),
          
          // Main content
          SafeArea(
            child: AnimatedBuilder(
              animation: _fadeAnimation,
              builder: (context, child) {
                return Opacity(
                  opacity: _fadeAnimation.value,
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: false, // Hide scrollbar
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.all(20.0),
                      child: _buildResponsiveLayout(),
                    ),
                  ),
                );
              },
            ),
          ),
          
          // Glitch overlay
          _buildGlitchOverlay(),
        ],
      ),
    );
  }

  Widget _buildResponsiveLayout() {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    
    // For very small screens, use compact layout
    if (screenHeight < 500 || screenWidth < 400) {
      return _buildCompactLayout();
    }
    
    // For normal screens, use standard layout
    return _buildStandardLayout();
  }

  Widget _buildCompactLayout() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 10),
        
        // Compact title
        Transform.scale(
          scale: 0.8,
          child: _buildGameOverTitle(),
        ),
        
        const SizedBox(height: 20),
        
        // Compact score display
        Transform.scale(
          scale: 0.9,
          child: _buildScoreDisplay(),
        ),
        
        const SizedBox(height: 15),
        
        // High score indicator (compact)
        if (_isNewHighScore)
          Transform.scale(
            scale: 0.8,
            child: _buildNewHighScoreIndicator(),
          ),
        
        const SizedBox(height: 20),
        
        // Compact buttons
        Transform.scale(
          scale: 0.9,
          child: _buildActionButtons(),
        ),
        
        const SizedBox(height: 15),
        
        // Compact bottom text
        Transform.scale(
          scale: 0.8,
          child: _buildBottomText(),
        ),
        
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildStandardLayout() {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: MediaQuery.of(context).size.height - 
            MediaQuery.of(context).padding.top - 
            MediaQuery.of(context).padding.bottom - 40,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top section
          Column(
            children: [
              SizedBox(height: MediaQuery.of(context).size.height * 0.05),
              
              // "Game Over" title dengan glitch effect
              _buildGameOverTitle(),
              
              SizedBox(height: MediaQuery.of(context).size.height * 0.06),
              
              // Score display
              _buildScoreDisplay(),
              
              SizedBox(height: MediaQuery.of(context).size.height * 0.04),
              
              // High score indicator
              if (_isNewHighScore)
                Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.of(context).size.height * 0.04),
                  child: _buildNewHighScoreIndicator(),
                ),
            ],
          ),
          
          // Middle section - Action buttons
          Padding(
            padding: EdgeInsets.symmetric(vertical: MediaQuery.of(context).size.height * 0.02),
            child: _buildActionButtons(),
          ),
          
          // Bottom section
          Column(
            children: [
              // Tips atau motivational text
              _buildBottomText(),
              SizedBox(height: MediaQuery.of(context).size.height * 0.03),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScanLines() {
    return CustomPaint(
      size: MediaQuery.of(context).size,
      painter: ScanLinePainter(),
    );
  }

  Widget _buildGameOverTitle() {
    return AnimatedBuilder(
      animation: _glitchAnimation,
      builder: (context, child) {
        return Stack(
          children: [
            // Glitch shadow layers
            if (_glitchAnimation.value > 0.5)
              Transform.translate(
                offset: Offset(
                  3 * _glitchAnimation.value,
                  2 * _glitchAnimation.value,
                ),
                child: _buildTitleText(Colors.red.withOpacity(0.6)),
              ),
            
            if (_glitchAnimation.value > 0.3)
              Transform.translate(
                offset: Offset(
                  -2 * _glitchAnimation.value,
                  -1 * _glitchAnimation.value,
                ),
                child: _buildTitleText(Colors.blue.withOpacity(0.6)),
              ),
            
            // Main title
            Transform.translate(
              offset: Offset(
                (Random().nextDouble() - 0.5) * 6 * _glitchAnimation.value,
                (Random().nextDouble() - 0.5) * 3 * _glitchAnimation.value,
              ),
              child: _buildTitleText(Colors.red),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitleText(Color color) {
    // Responsive font size berdasarkan ukuran layar
    final screenWidth = MediaQuery.of(context).size.width;
    final fontSize = screenWidth < 400 ? 32.0 : (screenWidth < 600 ? 36.0 : 42.0);
    
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        colors: [
          color,
          color.withOpacity(0.7),
          color,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(bounds),
      child: Text(
        'GAME\nOVER',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'PressStart2P',
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          height: 1.2,
        ),
      ),
    );
  }

  Widget _buildScoreDisplay() {
    // Responsive sizes
    final screenWidth = MediaQuery.of(context).size.width;
    final scoreFontSize = screenWidth < 400 ? 24.0 : (screenWidth < 600 ? 28.0 : 32.0);
    final highScoreFontSize = screenWidth < 400 ? 16.0 : (screenWidth < 600 ? 18.0 : 20.0);
    final labelFontSize = screenWidth < 400 ? 12.0 : 14.0;
    final padding = screenWidth < 400 ? 16.0 : 24.0;
    
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        border: Border.all(
          color: const Color(0xFF00FF41).withOpacity(0.5),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00FF41).withOpacity(0.2),
            blurRadius: 15,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'FINAL SCORE',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: labelFontSize,
              color: const Color(0xFF00FF41).withOpacity(0.8),
              fontWeight: FontWeight.normal,
            ),
          ),
          SizedBox(height: screenWidth < 400 ? 8 : 12),
          FittedBox(
            child: Text(
              _currentScore.toString().padLeft(6, '0'),
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: scoreFontSize,
                color: const Color(0xFF00FF41),
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          SizedBox(height: screenWidth < 400 ? 16 : 20),
          Text(
            'HIGH SCORE',
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: labelFontSize - 2,
              color: const Color(0xFFBF00FF).withOpacity(0.8),
              fontWeight: FontWeight.normal,
            ),
          ),
          SizedBox(height: screenWidth < 400 ? 6 : 8),
          FittedBox(
            child: Text(
              _highScore.toString().padLeft(6, '0'),
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: highScoreFontSize,
                color: const Color(0xFFBF00FF),
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewHighScoreIndicator() {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFD700).withOpacity(0.2),
              border: Border.all(
                color: const Color(0xFFFFD700),
                width: 2,
              ),
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD700).withOpacity(0.5),
                  blurRadius: 20,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: const Text(
              '★ NEW HIGH SCORE! ★',
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: 12,
                color: Color(0xFFFFD700),
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionButtons() {
    final screenHeight = MediaQuery.of(context).size.height;
    final buttonSpacing = screenHeight < 600 ? 12.0 : (screenHeight < 800 ? 16.0 : 20.0);
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Play Again button
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnimation.value,
              child: _buildRetroButton(
                text: 'PLAY AGAIN',
                color: const Color(0xFF00FF41),
                onPressed: () {
                  _cancelCountdown();
                  Navigator.pushReplacementNamed(context, '/game');
                },
              ),
            );
          },
        ),
        
        SizedBox(height: buttonSpacing),
        
        // Main Menu button with countdown
        _buildRetroButton(
          text: _menuCountdown > 0 ? 'MAIN MENU ($_menuCountdown)' : 'MAIN MENU',
          color: const Color(0xFF00BFFF),
          onPressed: () {
            _cancelCountdown();
            Navigator.pushReplacementNamed(context, '/');
          },
        ),
      ],
    );
  }

  Widget _buildRetroButton({
    required String text,
    required Color color,
    required VoidCallback onPressed,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final fontSize = screenWidth < 400 ? 12.0 : 14.0;
    final horizontalPadding = screenWidth < 400 ? 24.0 : 32.0;
    final verticalPadding = screenWidth < 400 ? 12.0 : 16.0;
    
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 300),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(4),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding, 
              vertical: verticalPadding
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
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: fontSize,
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

  Widget _buildBottomText() {
    final screenWidth = MediaQuery.of(context).size.width;
    final motivationalFontSize = screenWidth < 400 ? 8.0 : 10.0;
    final thanksFontSize = screenWidth < 400 ? 6.0 : 8.0;
    
    final List<String> motivationalTexts = [
      'Practice makes perfect!',
      'Try to beat your high score!',
      'The snake grows stronger...',
      'One more game won\'t hurt!',
      'Retro gaming never dies!',
    ];
    
    final randomText = motivationalTexts[Random().nextInt(motivationalTexts.length)];
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Text(
            randomText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: motivationalFontSize,
              color: Colors.white.withOpacity(0.6),
              fontWeight: FontWeight.normal,
            ),
          ),
          SizedBox(height: screenWidth < 400 ? 12 : 20),
          Text(
            'Thanks for playing!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: thanksFontSize,
              color: Colors.white.withOpacity(0.4),
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlitchOverlay() {
    return AnimatedBuilder(
      animation: _glitchAnimation,
      builder: (context, child) {
        if (_glitchAnimation.value == 0) return const SizedBox();
        
        return Stack(
          children: [
            // Random glitch bars
            ...List.generate(8, (index) {
              final random = Random(42 + index);
              return Positioned(
                left: random.nextDouble() * MediaQuery.of(context).size.width,
                top: random.nextDouble() * MediaQuery.of(context).size.height,
                child: Container(
                  width: random.nextDouble() * 150 + 100,
                  height: random.nextDouble() * 8 + 3,
                  color: [
                    Colors.red,
                    Colors.blue,
                    Colors.green,
                    Colors.white,
                  ][random.nextInt(4)]
                      .withOpacity(0.7 * _glitchAnimation.value),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

/// CustomPainter untuk scan lines statis
class ScanLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint scanPaint = Paint()
      ..color = Colors.white.withOpacity(0.03)
      ..strokeWidth = 1;

    // Draw horizontal scan lines
    for (double y = 0; y < size.height; y += 3) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        scanPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}