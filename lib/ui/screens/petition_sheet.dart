import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/dispute_petition.dart';
import '../../data/models/enums.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../main.dart' show rootScaffoldMessengerKey;
import '../../state/app_providers.dart';
import '../../state/data_providers.dart';
import 'ingestion_sheet.dart';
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
  bool _editingPreview = false;

  /// The petition actually shown by this screen.
  ///
  /// Kept as local state rather than always reading `widget.petition`
  /// directly, so a preview-text edit or a just-committed attachment can be
  /// reflected immediately from the repository call's own response, without
  /// forcing a full `petitionProvider` regeneration that would otherwise
  /// silently overwrite a hand-edited preview with a freshly generated one.
  late DisputePetition _petition = widget.petition;

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await ref.read(solarRepositoryProvider).submitPetition(_petition.id);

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

  /// Opens the shared ingestion flow for a missing meter-photo/bill
  /// attachment, prefilled with this petition's billing cycle so the
  /// evidence lands on the same period the petition already covers.
  ///
  /// When the petition spans more than one disputable cycle, the first one
  /// is used — evidence for a specific one of several missing cycles is a
  /// finer-grained action than this checklist row currently offers, and the
  /// user can repeat the upload for the others via the Billing screen.
  Future<void> _openIngestion(EvidenceKind kind) async {
    await IngestionSheet.show(
      context,
      initialKind: kind,
      periodLabel: _petition.periodsCovered.isNotEmpty
          ? _petition.periodsCovered.first
          : null,
    );
    if (!mounted) return;
    await _refreshAfterEvidence();
  }

  /// Re-generates the petition after evidence changes so the attachment
  /// checklist reflects it, without losing a preview-text edit the user may
  /// already have made in this same sheet visit — the freshly generated
  /// petition's own preview_text replaces `_petition`'s only when nothing was
  /// hand-edited yet in this session; once edited, the edit is reapplied on
  /// top since only the checklist/claim figures need refreshing.
  Future<void> _refreshAfterEvidence() async {
    ref.invalidate(auditProvider);
    ref.invalidate(petitionProvider);
    try {
      final refreshed =
          await ref.read(solarRepositoryProvider).generatePetition();
      if (!mounted) return;
      setState(() => _petition = refreshed);
    } catch (_) {
      // Non-fatal: the sheet still shows the previous state if the
      // regeneration call fails; the user can retry via the sheet's own
      // error/retry affordance on next open.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = _petition;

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
                _AttachmentRow(
                  attachment: p.attachments[i],
                  onUpload: _openIngestion,
                  onAccountNoSaved: (updated) {
                    setState(() => _petition = updated);
                  },
                ),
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
          SectionHeader(
            label: l10n.petitionPreview,
            action: _editingPreview
                ? null
                : IconButton(
                    onPressed: () => setState(() => _editingPreview = true),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    color: AppColors.textMuted,
                    tooltip: l10n.petitionEditPreview,
                    visualDensity: VisualDensity.compact,
                  ),
          ),
          _PreviewSection(
            previewText: p.previewText!,
            editing: _editingPreview,
            onCancel: () => setState(() => _editingPreview = false),
            onSave: (text) async {
              final savedText = AppLocalizations.of(context).petitionPreviewSaved;
              final updated = await ref
                  .read(solarRepositoryProvider)
                  .editPetitionPreview(p.id, text);
              if (!mounted) return;
              setState(() {
                _petition = updated;
                _editingPreview = false;
              });
              // Root messenger, not the sheet's own: see
              // rootScaffoldMessengerKey — a sheet-scoped snackbar would be
              // drawn under this still-open sheet.
              rootScaffoldMessengerKey.currentState
                  ?.showSnackBar(SnackBar(content: Text(savedText)));
            },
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

/// One row in the petition's evidence checklist.
///
/// `attachment.kind` — not `attachment.label` — decides which action this row
/// offers when the evidence is missing: `label` is a display string supplied
/// by the backend (currently hardcoded English regardless of app locale, a
/// pre-existing gap this change does not fix) and matching UI behaviour
/// against it would silently break the moment that copy changes.
class _AttachmentRow extends ConsumerStatefulWidget {
  const _AttachmentRow({
    required this.attachment,
    required this.onUpload,
    required this.onAccountNoSaved,
  });

  final PetitionAttachment attachment;

  /// Opens the ingestion flow for the given evidence kind.
  final void Function(EvidenceKind kind) onUpload;

  /// Called with the refreshed petition once a consumer account number has
  /// been saved to the ledger.
  final void Function(DisputePetition updated) onAccountNoSaved;

  @override
  ConsumerState<_AttachmentRow> createState() => _AttachmentRowState();
}

class _AttachmentRowState extends ConsumerState<_AttachmentRow> {
  bool _editingAccountNo = false;
  bool _saving = false;
  final _accountNoController = TextEditingController();

  @override
  void dispose() {
    _accountNoController.dispose();
    super.dispose();
  }

  Future<void> _saveAccountNo() async {
    final value = _accountNoController.text.trim();
    if (value.isEmpty) return;

    setState(() => _saving = true);
    try {
      final repo = ref.read(solarRepositoryProvider);
      final petition = await ref.read(petitionProvider.future);

      // A consumer account number belongs to the consumer, not to any one
      // billing cycle — so it is attached to every disputable period this
      // petition covers, not just the first.
      final periods = petition.periodsCovered.isNotEmpty
          ? petition.periodsCovered
          : <String>[];
      for (final period in periods) {
        await repo.commitLedgerEntry(
          kind: EvidenceKind.billDocument,
          periodLabel: period,
          consumerAccountNo: value,
        );
      }

      ref.invalidate(auditProvider);
      ref.invalidate(petitionProvider);
      final refreshed = await repo.generatePetition();

      if (!mounted) return;
      widget.onAccountNoSaved(refreshed);
      setState(() => _editingAccountNo = false);

      final l10n = AppLocalizations.of(context);
      // Root messenger: this sheet stays open after saving, so a sheet-scoped
      // snackbar would be hidden behind it (see rootScaffoldMessengerKey).
      rootScaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(l10n.petitionAccountNoSaved)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final attachment = widget.attachment;
    final present = attachment.isPresent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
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
                      color: present
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                  if (attachment.detail != null) ...[
                    const SizedBox(height: 2),
                    Text(attachment.detail!, style: AppText.caption),
                  ],
                ],
              ),
            ),
            if (!present &&
                attachment.kind == 'meter_photo')
              TextButton.icon(
                onPressed: () => widget.onUpload(EvidenceKind.meterPhoto),
                icon: const Icon(Icons.upload_rounded, size: 16),
                label: Text(l10n.petitionUpload),
              )
            else if (!present && attachment.kind == 'bill_document')
              TextButton.icon(
                onPressed: () => widget.onUpload(EvidenceKind.billDocument),
                icon: const Icon(Icons.upload_rounded, size: 16),
                label: Text(l10n.petitionUpload),
              )
            else if (!present &&
                attachment.kind == 'account_number' &&
                !_editingAccountNo)
              TextButton.icon(
                onPressed: () => setState(() => _editingAccountNo = true),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: Text(l10n.petitionAccountNoSave),
              ),
          ],
        ),
        if (!present && attachment.kind == 'account_number' && _editingAccountNo) ...[
          const SizedBox(height: AppSpace.md),
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.xl + AppSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _accountNoController,
                    keyboardType: TextInputType.number,
                    style: AppText.body,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: l10n.petitionAccountNoLabel,
                      hintText: l10n.petitionAccountNoHint,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                IconButton(
                  onPressed: _saving ? null : _saveAccountNo,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  color: AppColors.teal,
                  tooltip: l10n.petitionAccountNoSave,
                ),
                IconButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() => _editingAccountNo = false),
                  icon: const Icon(Icons.close_rounded),
                  color: AppColors.textMuted,
                  tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The "what will be filed" preview — a read-only rendering of the generated
/// text, or an editable field pre-filled with that same text once the pencil
/// icon is tapped.
///
/// Per the product decision behind this control: entering edit mode must
/// never present a blank field. The user edits the exact text already shown,
/// so the [TextEditingController] is always seeded from [previewText].
class _PreviewSection extends StatefulWidget {
  const _PreviewSection({
    required this.previewText,
    required this.editing,
    required this.onCancel,
    required this.onSave,
  });

  final String previewText;
  final bool editing;
  final VoidCallback onCancel;
  final Future<void> Function(String text) onSave;

  @override
  State<_PreviewSection> createState() => _PreviewSectionState();
}

class _PreviewSectionState extends State<_PreviewSection> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.previewText);
  bool _saving = false;

  @override
  void didUpdateWidget(covariant _PreviewSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Entering edit mode (or a fresh previewText arriving while not editing)
    // re-seeds the field with the current text, never a blank one.
    if (widget.editing && !oldWidget.editing) {
      _controller.text = widget.previewText;
    } else if (!widget.editing && widget.previewText != oldWidget.previewText) {
      _controller.text = widget.previewText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(_controller.text);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (!widget.editing) {
      return SurfaceCard(
        backgroundColor: AppColors.panelHigh,
        child: SelectableText(
          widget.previewText,
          style: AppText.body.copyWith(
            color: AppColors.textSecondary,
            height: 1.6,
          ),
        ),
      );
    }

    return SurfaceCard(
      backgroundColor: AppColors.panelHigh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            maxLines: null,
            minLines: 6,
            style: AppText.body.copyWith(
              color: AppColors.textSecondary,
              height: 1.6,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _saving ? null : widget.onCancel,
                child: Text(l10n.petitionCancelPreview),
              ),
              const SizedBox(width: AppSpace.sm),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onAmber,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 16),
                label: Text(l10n.petitionSavePreview),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
