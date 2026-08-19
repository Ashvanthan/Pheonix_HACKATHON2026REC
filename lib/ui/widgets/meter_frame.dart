import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A corner-bracket guide for aiming at a meter's digit display.
///
/// Brackets rather than a full rectangle: an unbroken outline invites the user
/// to line the frame up with the meter's own bezel, which puts the digits too
/// small in the shot. Corners mark the region without suggesting an edge to
/// match, and they leave the display itself unobscured while aiming.
class MeterFrame extends StatelessWidget {
  const MeterFrame({
    super.key,
    this.aspectRatio = 2.6,
    this.color = AppColors.amber,
    this.child,
  });

  /// Wide and short, like a seven-segment register.
  final double aspectRatio;

  final Color color;

  /// The camera preview or captured image sitting behind the guide.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (child != null) ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
          CustomPaint(painter: _BracketPainter(color: color)),
        ],
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  const _BracketPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Bracket arms are a fixed proportion of the shorter side, so the guide
    // keeps its shape whether it is on a phone or a wide browser window.
    final arm = size.shortestSide * 0.22;
    const inset = 2.0;

    void corner(Offset origin, double dx, double dy) {
      canvas.drawLine(origin, origin.translate(arm * dx, 0), paint);
      canvas.drawLine(origin, origin.translate(0, arm * dy), paint);
    }

    corner(const Offset(inset, inset), 1, 1);
    corner(Offset(size.width - inset, inset), -1, 1);
    corner(Offset(inset, size.height - inset), 1, -1);
    corner(Offset(size.width - inset, size.height - inset), -1, -1);
  }

  @override
  bool shouldRepaint(_BracketPainter oldDelegate) => oldDelegate.color != color;
}
