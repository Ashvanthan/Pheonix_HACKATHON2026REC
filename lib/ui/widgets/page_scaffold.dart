import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';

/// Constrains content to a readable column and centres it.
///
/// The same screens run on a phone and in a desktop browser. Without this, text
/// measures stretch to a monitor's width and become unreadable; with it, the
/// layout simply stops growing at a sensible measure.
class ContentColumn extends StatelessWidget {
  const ContentColumn({
    super.key,
    required this.child,
    this.maxWidth = AppSpace.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Breakpoints, named for what changes rather than for device categories.
class Breakpoints {
  const Breakpoints._();

  /// At and above this width, navigation moves from a bottom bar to a side rail
  /// and multi-column layouts become available.
  static const double expanded = 900;

  /// Two-column content becomes comfortable here.
  static const double medium = 640;

  static bool isExpanded(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= expanded;

  static bool isAtLeastMedium(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= medium;
}

/// A screen header with an optional subtitle and trailing action.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpace.xs),
                Text(subtitle!, style: AppText.body),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpace.md),
          trailing!,
        ],
      ],
    );
  }
}
