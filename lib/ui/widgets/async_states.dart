import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../l10n/generated/app_localizations.dart';
import 'surface_card.dart';

/// Skeleton placeholder used while a screen's first payload is in flight.
///
/// A shimmering block that matches the shape of the content it replaces reads
/// as "this is loading" far better than a spinner floating in empty space, and
/// it stops the layout jumping when data lands.
class SkeletonBlock extends StatefulWidget {
  const SkeletonBlock({
    super.key,
    this.height = 16,
    this.width,
    this.borderRadius = AppRadius.sm,
  });

  final double height;
  final double? width;
  final BorderRadius borderRadius;

  @override
  State<SkeletonBlock> createState() => _SkeletonBlockState();
}

class _SkeletonBlockState extends State<SkeletonBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A pulsing placeholder is ambient motion; honour reduced-motion by holding
    // it at a steady mid-opacity instead.
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (reduceMotion) {
      return _box(0.5);
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => _box(0.3 + 0.35 * _controller.value),
    );
  }

  Widget _box(double alpha) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: AppColors.grid.withValues(alpha: alpha),
          borderRadius: widget.borderRadius,
        ),
      );
}

/// The standard loading state for a full screen.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.lines = 3});

  final int lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBlock(height: 120, borderRadius: AppRadius.lg),
          const SizedBox(height: AppSpace.xl),
          for (var i = 0; i < lines; i++) ...[
            SkeletonBlock(height: 76, width: double.infinity),
            if (i != lines - 1) const SizedBox(height: AppSpace.md),
          ],
        ],
      ),
    );
  }
}

/// Shown when a request succeeded but there is nothing to display yet.
///
/// An empty screen is an invitation to act, so it names the reason and, where
/// possible, offers the next step rather than just saying "no data".
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_rounded,
    this.onAction,
    this.actionLabel,
  });

  final String title;
  final String message;
  final IconData icon;
  final VoidCallback? onAction;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.panelHigh,
                borderRadius: AppRadius.lg,
              ),
              child: Icon(icon, size: 28, color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(title, style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.sm),
            Text(message, style: AppText.body, textAlign: TextAlign.center),
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: AppSpace.xl),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown when a request failed.
///
/// Copy comes from [EnumLabels.apiErrorMessage] — never from the backend's
/// message field — so no stack trace can surface (CLAUDE.md Section 12). Retry
/// is offered only for failures that could plausibly succeed on a second try.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.error,
    this.onRetry,
  });

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final apiError = error is ApiException ? error as ApiException : null;

    final message = apiError != null
        ? l10n.apiErrorMessage(apiError)
        : l10n.errorUnknown;

    final canRetry = onRetry != null && (apiError?.isRetryable ?? true);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.coral.withValues(alpha: 0.14),
                borderRadius: AppRadius.lg,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 28,
                color: AppColors.coral,
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(l10n.errorTitle, style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.sm),
            Text(message, style: AppText.body, textAlign: TextAlign.center),
            if (canRetry) ...[
              const SizedBox(height: AppSpace.xl),
              FilledButton(
                onPressed: onRetry,
                child: Text(l10n.actionRetry),
              ),
            ],
            // The request id is the one thing a developer needs to find the
            // failure in backend logs; it is deliberately quiet and never
            // accompanied by a message or trace.
            if (apiError?.requestId != null) ...[
              const SizedBox(height: AppSpace.lg),
              SelectableText(
                apiError!.requestId!,
                style: AppText.caption.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A slim banner marking data as older than a live reading, so a cached
/// dashboard is never mistaken for the current state of the roof.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key, required this.label, this.onRefresh});

  final String label;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      backgroundColor: AppColors.panelHigh,
      child: Row(
        children: [
          const Icon(Icons.history_rounded, size: 15, color: AppColors.textMuted),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(label, style: AppText.caption)),
          if (onRefresh != null)
            TextButton(
              onPressed: onRefresh,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(AppLocalizations.of(context).actionRefresh),
            ),
        ],
      ),
    );
  }
}
