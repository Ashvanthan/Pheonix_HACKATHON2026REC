import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// Two bars on one scale: what the meter recorded, and what the bill paid for.
///
/// This is the signature of the billing audit. A single number ("15 kWh short")
/// asks to be trusted; two bars drawn against the same axis show the shortfall
/// as a visible gap that a reader can measure with their eye — which is what
/// makes a row of these usable as evidence in front of someone who has no
/// reason to trust the app.
///
/// The upper rail is amber because it is generation, the same meaning amber
/// carries everywhere else in SolarNexus. The lower rail is deliberately cool
/// and recessive: it is the utility's account of the same energy, and it should
/// read as a claim about the amber bar rather than as a second quantity.
class DualRail extends StatelessWidget {
  const DualRail({
    super.key,
    required this.meterValue,
    required this.billedValue,
    required this.scaleMax,
    this.height = 9,
    this.gap = 3,
    this.showShortfallNotch = true,
    this.animate = true,
  });

  /// The meter reading — ground truth.
  final double meterValue;

  /// What the DISCOM credited.
  final double billedValue;

  /// Shared upper bound across every row, so bars are comparable down a column.
  /// Without one shared scale the gaps would be meaningless.
  final double scaleMax;

  final double height;
  final double gap;

  /// Draws the missing segment in coral on the lower rail.
  final bool showShortfallNotch;

  final bool animate;

  @override
  Widget build(BuildContext context) {
    final safeMax = scaleMax <= 0 ? 1.0 : scaleMax;
    final meterFraction = (meterValue / safeMax).clamp(0.0, 1.0);
    final billedFraction = (billedValue / safeMax).clamp(0.0, 1.0);

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = (animate && !reduceMotion)
        ? const Duration(milliseconds: 620)
        : Duration.zero;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Rail(
              fraction: meterFraction * t,
              height: height,
              gradient: const LinearGradient(
                colors: [AppColors.amberDeep, AppColors.amber],
              ),
            ),
            SizedBox(height: gap),
            _Rail(
              fraction: billedFraction * t,
              height: height,
              // The shortfall is drawn as the remainder of the meter bar that
              // the credit failed to cover — so the coral only ever spans the
              // distance between the two rails above and below it.
              shortfallTo: showShortfallNotch && meterFraction > billedFraction
                  ? meterFraction * t
                  : null,
              gradient: const LinearGradient(
                colors: [Color(0xFF4A5691), Color(0xFF6B79BC)],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.fraction,
    required this.height,
    required this.gradient,
    this.shortfallTo,
  });

  final double fraction;
  final double height;
  final Gradient gradient;

  /// When set, coral fills from [fraction] out to this fraction.
  final double? shortfallTo;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        return SizedBox(
          height: height,
          width: width,
          child: Stack(
            children: [
              // Track. Faint, so an empty rail still shows the axis it is
              // measured against.
              Container(
                decoration: BoxDecoration(
                  color: AppColors.grid.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
              if (shortfallTo != null)
                Positioned(
                  left: width * fraction,
                  width: (width * (shortfallTo! - fraction)).clamp(0.0, width),
                  top: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.coral.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(height / 2),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: (width * fraction).clamp(0.0, width),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: gradient,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The key that makes a column of [DualRail]s readable.
///
/// Shown once above the ledger rather than repeated per row — the rails are
/// only ambiguous until the reader has been told what the two colours mean.
class DualRailLegend extends StatelessWidget {
  const DualRailLegend({
    super.key,
    required this.meterLabel,
    required this.billedLabel,
  });

  final String meterLabel;
  final String billedLabel;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.lg,
      runSpacing: AppSpace.sm,
      children: [
        _LegendDot(color: AppColors.amber, label: meterLabel),
        _LegendDot(color: const Color(0xFF6B79BC), label: billedLabel),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Text(label, style: AppText.caption),
      ],
    );
  }
}
