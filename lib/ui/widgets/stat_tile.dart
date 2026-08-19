import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A labelled figure with its unit.
///
/// The unit is set separately from the value rather than concatenated into one
/// string, so the number keeps the tabular display treatment while the unit
/// stays quiet — which is what stops a row of readings from looking like body
/// text.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.valueColor,
    this.icon,
    this.emphasis = StatEmphasis.normal,
  });

  final String label;
  final String value;
  final String? unit;
  final Color? valueColor;
  final IconData? icon;
  final StatEmphasis emphasis;

  @override
  Widget build(BuildContext context) {
    final valueStyle = switch (emphasis) {
      StatEmphasis.hero => AppText.hero.copyWith(fontSize: 40),
      StatEmphasis.normal => AppText.metric,
      StatEmphasis.compact => AppText.metric.copyWith(fontSize: 20),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: AppColors.textMuted),
              const SizedBox(width: AppSpace.xs + 2),
            ],
            Flexible(
              child: Text(
                label.toUpperCase(),
                style: AppText.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        // Baseline alignment keeps the unit sitting on the number's baseline
        // rather than floating at the centre of its cap height.
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                style: valueStyle.copyWith(color: valueColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (unit != null) ...[
              const SizedBox(width: AppSpace.xs + 2),
              Text(unit!, style: AppText.unit),
            ],
          ],
        ),
      ],
    );
  }
}

enum StatEmphasis { hero, normal, compact }

/// Lays stat tiles out in a responsive grid that reflows by available width
/// rather than by a device-class breakpoint, so it behaves on a phone, a split
/// tablet and a browser window being dragged.
class StatGrid extends StatelessWidget {
  const StatGrid({
    super.key,
    required this.children,
    this.minTileWidth = 150,
    this.spacing = AppSpace.lg,
  });

  final List<Widget> children;
  final double minTileWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        final columns = math.max(
          1,
          ((available + spacing) / (minTileWidth + spacing)).floor(),
        );
        final tileWidth = (available - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing + 4,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }
}
