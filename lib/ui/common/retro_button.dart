import 'package:flutter/material.dart';

class RetroButton extends StatelessWidget {
  final String text;
  final Color color;
  final VoidCallback onPressed;
  final double? width;
  final bool isPrimary;

  const RetroButton({
    super.key,
    required this.text,
    required this.color,
    required this.onPressed,
    this.width,
    this.isPrimary = false,
  });

  @override
  Widget build(BuildContext context) {
    // Screen width for responsive calculations
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 400;

    // Responsive dimensions
    final fontSize = isSmallScreen ? 12.0 : 14.0;
    final horizontalPadding = isSmallScreen ? 16.0 : 24.0;
    final verticalPadding = isSmallScreen ? 12.0 : 16.0;

    return Semantics(
      button: true,
      label: text,
      child: Container(
        width: width ?? double.infinity,
        constraints: const BoxConstraints(maxWidth: 300, minHeight: 48),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(4),
            splashColor: color.withValues(alpha: 0.2),
            highlightColor: color.withValues(alpha: 0.1),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: color, width: 2),
                borderRadius: BorderRadius.circular(4),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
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
                    style: TextStyle(fontSize: fontSize, color: color),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
