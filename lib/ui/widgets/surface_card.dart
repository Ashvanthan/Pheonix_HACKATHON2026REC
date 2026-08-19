import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// The standard raised surface. One card treatment across the app so the eye
/// learns a single container shape.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.borderColor,
    this.backgroundColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Set when a card carries a status, so the border echoes the state colour.
  final Color? borderColor;

  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.panel,
        borderRadius: AppRadius.lg,
        border: Border.all(color: borderColor ?? AppColors.grid, width: 1),
      ),
      child: child,
    );

    if (onTap == null) return decorated;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lg,
        child: decorated,
      ),
    );
  }
}

/// A small uppercase eyebrow that introduces a section.
///
/// The trailing rule is what turns a label into a section header without
/// needing a heavier type size.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.label,
    this.action,
  });

  final String label;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label.toUpperCase(),
              style: AppText.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          const Expanded(child: Divider(color: AppColors.grid)),
          if (action != null) ...[
            const SizedBox(width: AppSpace.md),
            action!,
          ],
        ],
      ),
    );
  }
}
