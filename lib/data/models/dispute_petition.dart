import 'json_utils.dart';

/// A generated CGRF grievance petition, ready for review and submission.
///
/// The app does not compose the legal text — statutory citations and claim
/// wording are the backend's responsibility, because getting them wrong has
/// consequences beyond a bad screen. What the app owns is showing the user
/// exactly what will be filed in their name before they file it.
class DisputePetition {
  const DisputePetition({
    required this.id,
    required this.referenceNo,
    required this.generatedAt,
    required this.claimedKwh,
    required this.claimedInr,
    required this.periodsCovered,
    required this.attachments,
    this.pdfUrl,
    this.portalUrl,
    this.forumName,
    this.legalBasis = const [],
    this.submittedAt,
    this.previewText,
  });

  final String id;

  /// The reference the user quotes when following up with the forum.
  final String referenceNo;

  final DateTime generatedAt;

  /// Total units and rupees demanded across every cycle in the petition.
  final double claimedKwh;
  final double claimedInr;

  /// Human-readable cycle labels this petition covers ("July 2026", …).
  final List<String> periodsCovered;

  final List<PetitionAttachment> attachments;

  /// Where the rendered PDF can be downloaded.
  final String? pdfUrl;

  /// The DISCOM's online grievance portal, when one exists for this state.
  final String? portalUrl;

  /// e.g. "CGRF — TANGEDCO, Coimbatore".
  final String? forumName;

  /// The statutes and regulations cited, supplied by the backend as display
  /// strings. Never assembled client-side.
  final List<String> legalBasis;

  /// Set once the petition has been filed.
  final DateTime? submittedAt;

  /// A plain-text rendering of the petition body, so the user can read the
  /// claim without a PDF viewer.
  final String? previewText;

  factory DisputePetition.fromJson(Map<String, dynamic> json) {
    return DisputePetition(
      id: asString(json['id']),
      referenceNo: asString(json['reference_no']),
      generatedAt: asDateTimeOrNull(json['generated_at']) ?? DateTime.now(),
      claimedKwh: asDouble(json['claimed_kwh']),
      claimedInr: asDouble(json['claimed_inr']),
      periodsCovered: (json['periods_covered'] as List?)
              ?.map((e) => asString(e))
              .where((e) => e.isNotEmpty)
              .toList(growable: false) ??
          const [],
      attachments: asMapList(json['attachments'])
          .map(PetitionAttachment.fromJson)
          .toList(growable: false),
      pdfUrl: asStringOrNull(json['pdf_url']),
      portalUrl: asStringOrNull(json['portal_url']),
      forumName: asStringOrNull(json['forum_name']),
      legalBasis: (json['legal_basis'] as List?)
              ?.map((e) => asString(e))
              .where((e) => e.isNotEmpty)
              .toList(growable: false) ??
          const [],
      submittedAt: asDateTimeOrNull(json['submitted_at']),
      previewText: asStringOrNull(json['preview_text']),
    );
  }

  bool get isSubmitted => submittedAt != null;

  /// True when every attachment the backend listed is actually present, which
  /// is what the checklist in the review modal reflects.
  bool get isComplete => attachments.every((a) => a.isPresent);
}

/// One item in the petition's evidence bundle.
class PetitionAttachment {
  const PetitionAttachment({
    required this.label,
    required this.isPresent,
    this.url,
    this.detail,
    this.kind,
  });

  final String label;

  /// False when the backend expected this document but does not have it — the
  /// checklist shows the gap rather than hiding an incomplete filing.
  final bool isPresent;

  final String? url;

  /// Supporting line, e.g. "3 photographs, EXIF verified".
  final String? detail;

  /// Stable discriminator for which evidence slot this row is —
  /// `"meter_photo"`, `"bill_document"` or `"account_number"`.
  ///
  /// Deliberately separate from [label]: `label` is a display string (and,
  /// today, English-only regardless of app locale — a pre-existing gap in
  /// the backend, not something this field fixes). Driving UI behaviour
  /// (which upload flow a row's action button should open) off [label]
  /// would silently break the moment that copy changes, so [kind] exists as
  /// the value to switch on instead. Null only for older cached responses
  /// from before this field existed.
  final String? kind;

  factory PetitionAttachment.fromJson(Map<String, dynamic> json) {
    return PetitionAttachment(
      label: asString(json['label']),
      isPresent: asBool(json['is_present'], fallback: true),
      url: asStringOrNull(json['url']),
      detail: asStringOrNull(json['detail']),
      kind: asStringOrNull(json['kind']),
    );
  }
}
