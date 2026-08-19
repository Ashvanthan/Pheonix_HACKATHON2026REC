import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';

/// A compact status badge. Colour and icon both come from [StatusStyle], so a
/// status is never conveyed by colour alone — which keeps it readable for
/// colour-blind users and in bright sunlight.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.style,
    this.compact = false,
  });

  final String label;
  final StatusStyle style;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpace.sm : AppSpace.md,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: style.surface,
        borderRadius: AppRadius.pill,
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: compact ? 12 : 14, color: style.color),
          SizedBox(width: compact ? 4 : 6),
          Text(
            label,
            style: (compact ? AppText.caption : AppText.bodyStrong).copyWith(
              color: style.color,
              fontSize: compact ? 11 : 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
