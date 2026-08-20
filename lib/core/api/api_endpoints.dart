/// The complete published API surface from CLAUDE.md Section 9.
///
/// Paths are declared once here so a contract change is a one-file edit that
/// can be reviewed against the contract document.
class ApiEndpoints {
  const ApiEndpoints._();

  static const String dashboard = '/dashboard';

  static const String performanceCurrent = '/performance/current';
  static const String performanceHistory = '/performance/history';
  static const String performanceAnalyze = '/performance/analyze';

  /// The system IDs the backend's scheduler is actually monitoring right now.
  ///
  /// Not in CLAUDE.md Section 9 — an addition so the client never has to
  /// hardcode a system_id and hope it still matches whatever the backend
  /// loaded from its data store this time.
  static const String performanceSystems = '/performance/systems';

  static const String forecast7Day = '/forecast/7day';
  static const String forecastHistory = '/forecast/history';

  static const String advocateCurrent = '/advocate/current';
  static const String advocateAnalyze = '/advocate/analyze';

  // ── Forensic billing audit ─────────────────────────────────────────────
  // Extensions to Agent 2 for the meter-versus-bill audit trail. These are
  // additive: the Section 9 paths above keep their published behaviour.

  /// Rolling audit position plus the 12-month ledger.
  static const String advocateAudit = '/advocate/audit';

  /// Submits a net-meter photograph for OCR extraction.
  static const String advocateScanMeter = '/advocate/ingest/meter';

  /// Submits a DISCOM bill (PDF or image) for key-value extraction.
  static const String advocateParseBill = '/advocate/ingest/bill';

  /// Commits a confirmed reading to the ledger.
  static const String advocateLedgerEntry = '/advocate/ledger';

  /// Generates the CGRF petition for the currently disputable cycles.
  static const String advocatePetition = '/advocate/petition';

  /// Marks a generated petition as filed.
  static const String advocatePetitionSubmit = '/advocate/petition/submit';

  /// Persists a user's in-place rewrite of a petition's preview text.
  static const String advocatePetitionEdit = '/advocate/petition/edit';

  static const String alerts = '/alerts';

  static const String reportsWeekly = '/reports/weekly';
  static const String reportsMonthly = '/reports/monthly';
}
