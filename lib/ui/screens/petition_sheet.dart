import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/dispute_petition.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/app_providers.dart';
import '../../state/data_providers.dart';
import '../widgets/async_states.dart';
import '../widgets/surface_card.dart';

/// The 1-tap dispute review: what will be filed, in the user's name.
///
/// The generated document is presented for reading before any submit control
/// appears. Filing a statutory grievance is not an action to make frictionless
/// — the user is putting their name to these figures, so the sheet is built to
/// be read, and the CTA sits at the end of that reading rather than the top.
class PetitionSheet extends ConsumerWidget {
  const PetitionSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PetitionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(petitionProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.night,
            borderRadius: BorderRadius.vertical(top: AppRadius.lgR),
            border: Border(top: BorderSide(color: AppColors.grid)),
          ),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: AppSpace.md),
                decoration: BoxDecoration(
                  color: AppColors.grid,
                  borderRadius: AppRadius.pill,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.petitionTitle, style: AppText.title),
                          Text(l10n.petitionSubtitle, style: AppText.caption),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.textMuted,
                      tooltip:
                          MaterialLocalizations.of(context).closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Expanded(
                child: async.when(
                  loading: () => _Generating(l10n: l10n),
                  error: (error, _) => ErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(petitionProvider),
                  ),
                  data: (petition) => _PetitionBody(
                    petition: petition,
                    scrollController: scrollController,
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

class _Generating extends StatelessWidget {
  const _Generating({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              l10n.petitionGenerating,
              style: AppText.body,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PetitionBody extends ConsumerStatefulWidget {
  const _PetitionBody({
    required this.petition,
    required this.scrollController,
  });

  final DisputePetition petition;
  final ScrollController scrollController;

  @override
  ConsumerState<_PetitionBody> createState() => _PetitionBodyState();
}

class _PetitionBodyState extends ConsumerState<_PetitionBody> {
  bool _submitting = false;

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await ref
          .read(solarRepositoryProvider)
          .submitPetition(widget.petition.id);

      // A filed petition changes every disputed row's status, so the ledger
      // behind this sheet is no longer accurate.
      ref.invalidate(auditProvider);
      ref.invalidate(petitionProvider);

      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.petitionSubmitted)),
      );
      Navigator.of(context).maybePop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = widget.petition;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.sm,
        AppSpace.page,
        AppSpace.xxxl,
      ),
      children: [
        // The claim, stated first — everything below is the support for it.
        SurfaceCard(
          backgroundColor: AppColors.coral.withValues(alpha: 0.08),
          borderColor: AppColors.coral.withValues(alpha: 0.30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.petitionClaimed.toUpperCase(), style: AppText.label),
              const SizedBox(height: AppSpace.sm),
              Text(
                Fmt.inr(p.claimedInr),
                style: AppText.hero.copyWith(fontSize: 42, color: AppColors.coral),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                '${Fmt.kwh(p.claimedKwh)} ${l10n.unitKwh} · '
                '${p.periodsCovered.length} × ${l10n.petitionPeriods.toLowerCase()}',
                style: AppText.body,
              ),
              if (p.forumName != null) ...[
                const Divider(color: AppColors.grid, height: AppSpace.xl),
                Text(l10n.petitionForum.toUpperCase(), style: AppText.label),
                const SizedBox(height: AppSpace.xs),
                Text(p.forumName!, style: AppText.bodyStrong),
              ],
              const SizedBox(height: AppSpace.md),
              Row(
                children: [
                  Text(l10n.petitionReference.toUpperCase(),
                      style: AppText.label),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: SelectableText(
                      p.referenceNo,
                      style: AppText.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),

        if (p.periodsCovered.isNotEmpty) ...[
          SectionHeader(label: l10n.petitionPeriods),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.sm,
            children: [
              for (final period in p.periodsCovered)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.panelHigh,
                    borderRadius: AppRadius.pill,
                    border: Border.all(color: AppColors.grid),
                  ),
                  child: Text(period, style: AppText.caption),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
        ],

        SectionHeader(label: l10n.petitionAttachments),
        SurfaceCard(
          child: Column(
            children: [
              for (var i = 0; i < p.attachments.length; i++) ...[
                _AttachmentRow(attachment: p.attachments[i]),
                if (i != p.attachments.length - 1)
                  const Divider(color: AppColors.grid, height: AppSpace.xl),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xl),

        if (p.legalBasis.isNotEmpty) ...[
          SectionHeader(label: l10n.petitionLegalBasis),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final citation in p.legalBasis)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 3),
                          child: Icon(Icons.balance_rounded,
                              size: 14, color: AppColors.textMuted),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text(citation, style: AppText.caption),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ],

        if (p.previewText != null) ...[
          SectionHeader(label: l10n.petitionPreview),
          SurfaceCard(
            backgroundColor: AppColors.panelHigh,
            child: SelectableText(
              p.previewText!,
              style: AppText.body.copyWith(
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ],

        // The warning sits immediately above the controls, where it is read as
        // part of the decision rather than as boilerplate at the top.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 15, color: AppColors.textMuted),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(l10n.petitionDisclaimer, style: AppText.caption),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),

        if (p.isSubmitted)
          SurfaceCard(
            backgroundColor: AppColors.teal.withValues(alpha: 0.10),
            borderColor: AppColors.teal.withValues(alpha: 0.30),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle_rounded,
                    size: 20, color: AppColors.teal),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.petitionSubmitted,
                          style: AppText.bodyStrong.copyWith(
                            color: AppColors.teal,
                          )),
                      const SizedBox(height: AppSpace.xs),
                      Text(l10n.petitionSubmittedBody, style: AppText.body),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          FilledButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onAmber,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(l10n.petitionSubmit),
          ),
          const SizedBox(height: AppSpace.md),
        ],

        if (p.pdfUrl != null)
          OutlinedButton.icon(
            onPressed: () => _open(p.pdfUrl!),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text(l10n.petitionDownload),
          ),
        if (p.portalUrl != null && !p.isSubmitted) ...[
          const SizedBox(height: AppSpace.md),
          TextButton.icon(
            onPressed: () => _open(p.portalUrl!),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: Text(p.portalUrl!),
          ),
        ],
      ],
    );
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.attachment});

  final PetitionAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final present = attachment.isPresent;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          present
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 18,
          color: present ? AppColors.teal : AppColors.textMuted,
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                attachment.label,
                style: AppText.bodyStrong.copyWith(
                  color: present ? AppColors.textPrimary : AppColors.textMuted,
                ),
              ),
              if (attachment.detail != null) ...[
                const SizedBox(height: 2),
                Text(attachment.detail!, style: AppText.caption),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
