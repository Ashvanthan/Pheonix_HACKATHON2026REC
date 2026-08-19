import 'package:flutter/material.dart';

import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/status_style.dart';
import '../../data/models/enums.dart';
import '../../l10n/generated/app_localizations.dart';
import 'surface_card.dart';

/// The action the user should take, rendered from `recommendation_code` alone.
///
/// Every agent screen ends with one of these. Because the copy is resolved from
/// the enum rather than the backend's prose, the same result speaks Tamil or
/// English without the backend knowing which.
class RecommendationCard extends StatelessWidget {
  const RecommendationCard({
    super.key,
    required this.code,
    required this.accent,
    this.footnote,
  });

  final RecommendationCode code;

  /// Tinted to the status that produced it, so the recommendation reads as the
  /// conclusion of the card above rather than a separate message.
  final Color accent;

  /// Optional extra line, e.g. the advocate agent's LLM explanation.
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SurfaceCard(
      backgroundColor: accent.withValues(alpha: 0.10),
      borderColor: accent.withValues(alpha: 0.30),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: AppRadius.md,
            ),
            child: Icon(
              AgentIcons.forRecommendation(code),
              size: 20,
              color: accent,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.recommendationTitle(code),
                  style: AppText.bodyStrong.copyWith(color: accent),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(l10n.recommendationBody(code), style: AppText.body),
                if (footnote != null && footnote!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(
                      color: AppColors.night.withValues(alpha: 0.35),
                      borderRadius: AppRadius.sm,
                    ),
                    child: Text(
                      footnote!,
                      style: AppText.caption.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
