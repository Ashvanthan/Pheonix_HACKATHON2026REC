import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/enum_labels.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/enums.dart';
import '../../data/models/extraction_result.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/ingestion_controller.dart';
import '../widgets/meter_frame.dart';
import '../widgets/surface_card.dart';

/// The dual-input ingestion flow, presented as a modal sheet.
///
/// Two pathways, one shape: submit a file, look at what the machine read,
/// correct it, save it. Keeping both tabs in one sheet is deliberate — the two
/// documents are halves of the same monthly comparison, and separating them
/// into different screens would hide that they belong together.
class IngestionSheet extends ConsumerStatefulWidget {
  const IngestionSheet({
    super.key,
    this.initialKind = EvidenceKind.meterPhoto,
    this.periodLabel,
  });

  final EvidenceKind initialKind;

  /// Prefills the billing-cycle field, e.g. when opened from a petition's
  /// attachment checklist so the evidence lands on the same cycle the
  /// petition already covers rather than a new/blank one.
  final String? periodLabel;

  static Future<void> show(
    BuildContext context, {
    EvidenceKind initialKind = EvidenceKind.meterPhoto,
    String? periodLabel,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => IngestionSheet(
        initialKind: initialKind,
        periodLabel: periodLabel,
      ),
    );
  }

  @override
  ConsumerState<IngestionSheet> createState() => _IngestionSheetState();
}

class _IngestionSheetState extends ConsumerState<IngestionSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialKind == EvidenceKind.meterPhoto ? 0 : 1,
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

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
            border: Border(
              top: BorderSide(color: AppColors.grid),
            ),
          ),
          child: Column(
            children: [
              const _SheetHandle(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(l10n.ingestTitle, style: AppText.title),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.textMuted,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabs,
                indicatorColor: AppColors.amber,
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: AppColors.amber,
                unselectedLabelColor: AppColors.textMuted,
                labelStyle: AppText.button,
                dividerColor: AppColors.grid,
                tabs: [
                  Tab(text: l10n.ingestTabMeter),
                  Tab(text: l10n.ingestTabBill),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _IngestionPane(
                      kind: EvidenceKind.meterPhoto,
                      initialPeriodLabel: widget.periodLabel,
                    ),
                    _IngestionPane(
                      kind: EvidenceKind.billDocument,
                      initialPeriodLabel: widget.periodLabel,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.symmetric(vertical: AppSpace.md),
      decoration: BoxDecoration(
        color: AppColors.grid,
        borderRadius: AppRadius.pill,
      ),
    );
  }
}

/// One pathway's full journey: prompt → uploading → confirm → saved.
class _IngestionPane extends ConsumerStatefulWidget {
  const _IngestionPane({required this.kind, this.initialPeriodLabel});

  final EvidenceKind kind;

  /// Prefills the billing-cycle field — see [IngestionSheet.periodLabel].
  final String? initialPeriodLabel;

  @override
  ConsumerState<_IngestionPane> createState() => _IngestionPaneState();
}

class _IngestionPaneState extends ConsumerState<_IngestionPane> {
  final _valueController = TextEditingController();
  final _importController = TextEditingController();
  late final _periodController =
      TextEditingController(text: widget.initialPeriodLabel ?? '');
  bool _showPeriodError = false;

  bool get _isMeter => widget.kind == EvidenceKind.meterPhoto;

  @override
  void dispose() {
    _valueController.dispose();
    _importController.dispose();
    _periodController.dispose();
    super.dispose();
  }

  IngestionController get _controller =>
      ref.read(ingestionControllerProvider(widget.kind).notifier);

  Future<void> _pickCamera() async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: ImageSource.camera,
      // The OCR stage wants detail in the digits; full-resolution captures are
      // mostly wasted bytes on a slow connection.
      maxWidth: 2400,
      imageQuality: 92,
    );
    if (shot == null) return;
    await _submit(await shot.readAsBytes(), shot.name);
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2400,
      imageQuality: 92,
    );
    if (shot == null) return;
    await _submit(await shot.readAsBytes(), shot.name);
  }

  Future<void> _pickDocument() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
    );
    if (file == null) return;

    // readAsBytes works on every platform, including web where the picked file
    // has no filesystem path to open.
    await _submit(await file.readAsBytes(), file.name);
  }

  Future<void> _submit(Uint8List bytes, String filename) async {
    await _controller.submit(bytes: bytes, filename: filename);

    if (!mounted) return;
    final state = ref.read(ingestionControllerProvider(widget.kind));
    final result = state.result;
    if (result == null) return;

    // Seed the editable fields from what the machine read, so confirming an
    // accurate extraction is a single tap.
    final value = result.primaryValue;
    _valueController.text = value == null ? '' : _trimZero(value);
    if (_isMeter) {
      final import = result.importKwh;
      _importController.text = import == null ? '' : _trimZero(import);
    }
    if (state.periodLabel != null && _periodController.text.isEmpty) {
      _periodController.text = state.periodLabel!;
    }
  }

  static String _trimZero(double v) {
    final s = v.toStringAsFixed(1);
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  Future<void> _save() async {
    final period = _periodController.text.trim();
    if (period.isEmpty) {
      setState(() => _showPeriodError = true);
      return;
    }
    setState(() => _showPeriodError = false);

    final parsed = double.tryParse(_valueController.text.trim());
    if (parsed != null) _controller.correctValue(parsed);

    if (_isMeter) {
      final parsedImport = double.tryParse(_importController.text.trim());
      if (parsedImport != null) _controller.correctImportValue(parsedImport);
    }

    _controller.setPeriodLabel(period);

    final saved = await _controller.commit();
    if (!mounted || !saved) return;

    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.ingestSaved)),
    );
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(ingestionControllerProvider(widget.kind));

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.lg,
        AppSpace.page,
        // Clear the on-screen keyboard when the correction field has focus.
        AppSpace.xxxl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        switch (state.stage) {
          IngestionStage.idle => _prompt(l10n),
          IngestionStage.uploading => _working(l10n, state),
          IngestionStage.failed => _failed(l10n, state),
          _ => _confirm(l10n, state),
        },
      ],
    );
  }

  Widget _prompt(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isMeter ? l10n.ingestMeterPrompt : l10n.ingestBillPrompt,
          style: AppText.titleLarge,
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          _isMeter ? l10n.ingestMeterHint : l10n.ingestBillHint,
          style: AppText.body,
        ),
        const SizedBox(height: AppSpace.xl),
        if (_isMeter)
          const MeterFrame()
        else
          const _DropZone(),
        const SizedBox(height: AppSpace.xl),
        if (_isMeter) ...[
          // Camera first: photographing the meter in front of you is the
          // primary path, picking an old shot is the fallback.
          FilledButton.icon(
            onPressed: _pickCamera,
            icon: const Icon(Icons.photo_camera_rounded, size: 20),
            label: Text(l10n.ingestTakePhoto),
          ),
          const SizedBox(height: AppSpace.md),
          OutlinedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.photo_library_rounded, size: 20),
            label: Text(l10n.ingestChooseImage),
          ),
        ] else
          FilledButton.icon(
            onPressed: _pickDocument,
            icon: const Icon(Icons.upload_file_rounded, size: 20),
            label: Text(l10n.ingestChooseFile),
          ),
      ],
    );
  }

  Widget _working(AppLocalizations l10n, IngestionState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.previewBytes != null) _preview(state.previewBytes!),
        const SizedBox(height: AppSpace.xl),
        const LinearProgressIndicator(
          color: AppColors.amber,
          backgroundColor: AppColors.grid,
        ),
        const SizedBox(height: AppSpace.md),
        Text(
          _isMeter ? l10n.ingestReading : l10n.ingestParsing,
          style: AppText.body,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _failed(AppLocalizations l10n, IngestionState state) {
    final error = state.error;
    final message = error is ApiException
        ? l10n.apiErrorMessage(error)
        : l10n.errorUnknown;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SurfaceCard(
          borderColor: AppColors.coral.withValues(alpha: 0.34),
          backgroundColor: AppColors.coral.withValues(alpha: 0.08),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.coral, size: 20),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.errorTitle, style: AppText.bodyStrong),
                    const SizedBox(height: AppSpace.xs),
                    Text(message, style: AppText.body),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        FilledButton(
          onPressed: _controller.reset,
          child: Text(l10n.actionRetry),
        ),
      ],
    );
  }

  Widget _confirm(AppLocalizations l10n, IngestionState state) {
    final result = state.result;
    if (result == null) return _prompt(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.ingestConfirmTitle, style: AppText.titleLarge),
        const SizedBox(height: AppSpace.sm),
        Text(l10n.ingestConfirmBody, style: AppText.body),
        const SizedBox(height: AppSpace.lg),

        // The photograph stays on screen beside the field: checking a reading
        // means comparing it against the source, so hiding the image here
        // would make the confirmation meaningless.
        if (state.previewBytes != null) ...[
          _preview(state.previewBytes!),
          const SizedBox(height: AppSpace.lg),
        ],

        if (result.isLowConfidence || result.warning != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.lg),
            child: _Advisory(
              text: result.warning ?? l10n.ingestLowConfidence,
            ),
          ),

        // The meter shows both registers at once, so both readings are
        // presented together as equal, editable fields — the import figure is
        // not secondary context, it is the other number on the same photo.
        if (_isMeter)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _ReadingField(
                  controller: _valueController,
                  label: l10n.ingestExtractedExport,
                  unit: l10n.unitKwh,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: _ReadingField(
                  controller: _importController,
                  label: l10n.ingestImportedUnits,
                  unit: l10n.unitKwh,
                ),
              ),
            ],
          )
        else
          _ReadingField(
            controller: _valueController,
            label: l10n.ingestExtractedCredit,
            unit: l10n.unitKwh,
          ),
        const SizedBox(height: AppSpace.lg),

        TextField(
          controller: _periodController,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.ingestPeriodLabel,
            hintText: l10n.ingestPeriodHint,
            errorText: _showPeriodError ? l10n.ingestNeedsPeriod : null,
          ),
          onChanged: (_) {
            if (_showPeriodError) setState(() => _showPeriodError = false);
          },
        ),

        // Everything below is read-only context straight off the bill — each
        // row appears only when the parser actually returned that field, so a
        // bill that carries no tariff line never shows an invented one. The
        // meter path has nothing left to show here: export and import are
        // both first-class fields above, not secondary context.
        if (!_isMeter && _hasBillContext(result)) ...[
          const SizedBox(height: AppSpace.lg),
          _ExtractedFromCard(l10n: l10n, rows: _billContextRows(l10n, result)),
        ],

        const SizedBox(height: AppSpace.xl),
        FilledButton(
          onPressed: state.isBusy ? null : _save,
          child: state.stage == IngestionStage.committing
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onAmber,
                  ),
                )
              : Text(l10n.ingestSave),
        ),
        const SizedBox(height: AppSpace.md),
        OutlinedButton(
          onPressed: state.isBusy ? null : _controller.reset,
          child: Text(_isMeter ? l10n.ingestRetake : l10n.ingestReplace),
        ),
      ],
    );
  }

  static bool _hasBillContext(ExtractionResult result) =>
      result.consumerAccountNo != null ||
      result.billingCycle != null ||
      result.billedImportKwh != null ||
      result.netBilledKwh != null ||
      result.tariffInr != null;

  /// Every row the document parser actually populated, in the order a reader
  /// would check them against the physical bill — account, cycle type, then
  /// the three unit figures, then the rate.
  static List<(String, String)> _billContextRows(
    AppLocalizations l10n,
    ExtractionResult result,
  ) {
    final rows = <(String, String)>[];
    if (result.consumerAccountNo != null) {
      rows.add((l10n.ingestAccountNo, result.consumerAccountNo!));
    }
    if (result.billingCycle != null) {
      rows.add((l10n.ingestBillingCycle, result.billingCycle!));
    }
    if (result.billedImportKwh != null) {
      rows.add((
        l10n.ingestBilledImport,
        '${Fmt.kwh(result.billedImportKwh!)} ${l10n.unitKwh}',
      ));
    }
    if (result.netBilledKwh != null) {
      rows.add((
        l10n.ingestNetBilled,
        '${Fmt.kwh(result.netBilledKwh!)} ${l10n.unitKwh}',
      ));
    }
    if (result.tariffInr != null) {
      rows.add((
        l10n.ingestTariff,
        '${l10n.unitInr}${Fmt.inrBare(result.tariffInr!)} / ${l10n.unitKwh}',
      ));
    }
    return rows;
  }

  Widget _preview(Uint8List bytes) {
    // A PDF's bytes are not an image; only render a preview when one can
    // actually be decoded.
    final name = ref.read(ingestionControllerProvider(widget.kind)).filename;
    if (name != null && name.toLowerCase().endsWith('.pdf')) {
      return _FileChip(filename: name);
    }

    return ClipRRect(
      borderRadius: AppRadius.md,
      child: Image.memory(
        bytes,
        height: 180,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _FileChip(filename: name ?? 'file'),
      ),
    );
  }
}

/// The editable extracted figure.
class _ReadingField extends StatelessWidget {
  const _ReadingField({
    required this.controller,
    required this.label,
    required this.unit,
  });

  final TextEditingController controller;
  final String label;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppText.label),
          const SizedBox(height: AppSpace.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  // Set in the metric face so a corrected figure looks like the
                  // reading it replaces, not like a form entry.
                  style: AppText.metric.copyWith(color: AppColors.amber),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text(unit, style: AppText.unit),
            ],
          ),
          const Divider(color: AppColors.grid, height: AppSpace.xl),
          Row(
            children: [
              const Icon(Icons.edit_rounded, size: 13, color: AppColors.textMuted),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).ingestConfirmBody,
                  style: AppText.caption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Advisory extends StatelessWidget {
  const _Advisory({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.md),
      backgroundColor: AppColors.saffron.withValues(alpha: 0.10),
      borderColor: AppColors.saffron.withValues(alpha: 0.30),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.visibility_rounded,
              size: 17, color: AppColors.saffron),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(
              text,
              style: AppText.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small labelled card grouping the read-only fields the document parser
/// actually returned.
///
/// Rows are supplied pre-filtered by the caller, so this widget never decides
/// what counts as present — it only lays out what it is given, which keeps
/// "only the fields the bill really has" a single decision made in one place.
class _ExtractedFromCard extends StatelessWidget {
  const _ExtractedFromCard({required this.l10n, required this.rows});

  final AppLocalizations l10n;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();

    return SurfaceCard(
      backgroundColor: AppColors.panelHigh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.ingestExtractedFrom.toUpperCase(), style: AppText.label),
          const SizedBox(height: AppSpace.md),
          for (var i = 0; i < rows.length; i++) ...[
            _ExtractedRow(label: rows[i].$1, value: rows[i].$2),
            if (i != rows.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.sm),
                child: Divider(color: AppColors.grid, height: 1),
              ),
          ],
        ],
      ),
    );
  }
}

class _ExtractedRow extends StatelessWidget {
  const _ExtractedRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label.toUpperCase(), style: AppText.label),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Text(
            value,
            style: AppText.bodyStrong,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _FileChip extends StatelessWidget {
  const _FileChip({required this.filename});

  final String filename;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      backgroundColor: AppColors.panelHigh,
      child: Row(
        children: [
          const Icon(Icons.description_rounded,
              size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Text(
              filename,
              style: AppText.bodyStrong,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// The bill upload target.
class _DropZone extends StatelessWidget {
  const _DropZone();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: AppRadius.lg,
        border: Border.all(color: AppColors.grid),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.picture_as_pdf_rounded,
              size: 30, color: AppColors.textMuted),
          const SizedBox(height: AppSpace.md),
          Text(
            kIsWeb ? 'PDF · PNG · JPG' : 'PDF · PNG · JPG',
            style: AppText.caption,
          ),
        ],
      ),
    );
  }
}
