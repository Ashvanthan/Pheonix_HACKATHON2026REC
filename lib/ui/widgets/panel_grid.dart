import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The SolarNexus signature: a photovoltaic module drawn as a lattice of cells,
/// lit in proportion to a real measured fraction.
///
/// This is not decoration. The share of lit cells *is* the performance ratio
/// (or forecast coverage, or credited share) — so the ornament and the datum
/// are the same thing, and a glance at the texture answers the question the
/// screen exists to answer.
///
/// Cells light in reading order with a soft leading edge, and the partially
/// filled cell at the boundary carries the fractional remainder, so a change
/// from 0.83 to 0.84 is visible rather than rounded away.
class PanelGrid extends StatelessWidget {
  const PanelGrid({
    super.key,
    required this.fraction,
    this.columns = 8,
    this.rows = 4,
    this.litColor = AppColors.amber,
    this.gap = 3,
    this.animate = true,
  });

  /// 0–1. Values outside the range are clamped rather than rejected, because
  /// this comes from live agent output.
  final double fraction;

  final int columns;
  final int rows;

  /// Colour of the lit cells — amber for generation, or a status colour when
  /// the grid is standing in for a health reading.
  final Color litColor;

  final double gap;

  /// Whether to animate the fill when the value changes. Disabled for static
  /// contexts such as list rows.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final target = fraction.isFinite ? fraction.clamp(0.0, 1.0) : 0.0;

    // Respect the platform's reduced-motion setting: an ambient fill animation
    // is exactly the kind of motion that setting exists to suppress.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (!animate || reduceMotion) {
      return CustomPaint(
        painter: _PanelGridPainter(
          fraction: target,
          columns: columns,
          rows: rows,
          litColor: litColor,
          gap: gap,
        ),
        child: const SizedBox.expand(),
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => CustomPaint(
        painter: _PanelGridPainter(
          fraction: value,
          columns: columns,
          rows: rows,
          litColor: litColor,
          gap: gap,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PanelGridPainter extends CustomPainter {
  _PanelGridPainter({
    required this.fraction,
    required this.columns,
    required this.rows,
    required this.litColor,
    required this.gap,
  });

  final double fraction;
  final int columns;
  final int rows;
  final Color litColor;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || columns <= 0 || rows <= 0) return;

    final cellWidth = (size.width - gap * (columns - 1)) / columns;
    final cellHeight = (size.height - gap * (rows - 1)) / rows;
    if (cellWidth <= 0 || cellHeight <= 0) return;

    final total = columns * rows;
    final litExact = fraction * total;

    final unlit = Paint()..color = AppColors.grid.withValues(alpha: 0.55);
    final radius = Radius.circular(math.min(cellWidth, cellHeight) * 0.18);

    for (var i = 0; i < total; i++) {
      final col = i % columns;
      final row = i ~/ columns;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          col * (cellWidth + gap),
          row * (cellHeight + gap),
          cellWidth,
          cellHeight,
        ),
        radius,
      );

      // How much of this particular cell is lit: 1 for fully lit cells, a
      // fraction for the single boundary cell, 0 beyond it.
      final cellFill = (litExact - i).clamp(0.0, 1.0);

      if (cellFill <= 0) {
        canvas.drawRRect(rect, unlit);
        continue;
      }

      // Lit cells deepen toward the far end of the module, the way a real panel
      // shades under raking light, so the fill has direction.
      final depth = total == 1 ? 0.0 : i / (total - 1);
      final base = Color.lerp(litColor, AppColors.amberDeep, depth * 0.55)!;

      canvas.drawRRect(
        rect,
        Paint()..color = base.withValues(alpha: 0.22 + 0.78 * cellFill),
      );

      // The leading edge gets a hairline highlight, which is what makes the
      // boundary legible at small sizes.
      if (cellFill > 0 && cellFill < 1) {
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = litColor.withValues(alpha: 0.5),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PanelGridPainter old) =>
      old.fraction != fraction ||
      old.columns != columns ||
      old.rows != rows ||
      old.litColor != litColor ||
      old.gap != gap;
}
