/// Shared enums from CLAUDE.md Section 11.
///
/// Every enum parses from its exact wire value and falls back to a defined
/// "unknown" member rather than throwing, so a backend that adds a case cannot
/// crash a shipped app. The wire value is preserved on the fallback member so
/// diagnostics can still show what arrived.
library;

/// `performance.status` — `normal` | `warning` | `critical`.
enum PerformanceStatus {
  normal('normal'),
  warning('warning'),
  critical('critical');

  const PerformanceStatus(this.wire);
  final String wire;

  static PerformanceStatus fromWire(String? value) {
    for (final s in PerformanceStatus.values) {
      if (s.wire == value) return s;
    }
    return PerformanceStatus.normal;
  }
}

/// `performance.cause` — the Random Forest's diagnosis.
enum PerformanceCause {
  normal('normal'),
  weather('weather'),
  soiling('soiling'),
  shading('shading'),
  clipping('clipping'),
  fault('fault'),
  unknown('unknown');

  const PerformanceCause(this.wire);
  final String wire;

  static PerformanceCause fromWire(String? value) {
    for (final c in PerformanceCause.values) {
      if (c.wire == value) return c;
    }
    return PerformanceCause.unknown;
  }
}

/// `forecast.severity` — `info` | `warning` | `critical`.
enum ForecastSeverity {
  info('info'),
  warning('warning'),
  critical('critical');

  const ForecastSeverity(this.wire);
  final String wire;

  static ForecastSeverity fromWire(String? value) {
    for (final s in ForecastSeverity.values) {
      if (s.wire == value) return s;
    }
    return ForecastSeverity.info;
  }
}

/// `advocate.status` — `verified` | `discrepancy` | `needs_review`.
enum AdvocateStatus {
  verified('verified'),
  discrepancy('discrepancy'),
  needsReview('needs_review');

  const AdvocateStatus(this.wire);
  final String wire;

  static AdvocateStatus fromWire(String? value) {
    for (final s in AdvocateStatus.values) {
      if (s.wire == value) return s;
    }
    return AdvocateStatus.needsReview;
  }
}

/// `recommendation_code` — the action the user should take.
///
/// [unknown] carries any code the backend introduces later; the UI renders the
/// raw code rather than pretending there is no recommendation.
enum RecommendationCode {
  cleanPanels('CLEAN_PANELS'),
  checkShading('CHECK_SHADING'),
  checkInverter('CHECK_INVERTER'),
  monitor('MONITOR'),
  prepareBackup('PREPARE_BACKUP'),
  reduceUsage('REDUCE_USAGE'),
  reviewBill('REVIEW_BILL'),
  reduceUsageAndPrepareBackup('REDUCE_USAGE_AND_PREPARE_BACKUP'),
  unknown('UNKNOWN');

  const RecommendationCode(this.wire);
  final String wire;

  static RecommendationCode fromWire(String? value) {
    for (final r in RecommendationCode.values) {
      if (r.wire == value) return r;
    }
    return RecommendationCode.unknown;
  }
}

/// Which agent produced a result. Used to route alerts to the right screen.
enum AgentType {
  performance('performance'),
  forecast('forecast'),
  advocate('advocate'),
  unknown('unknown');

  const AgentType(this.wire);
  final String wire;

  static AgentType fromWire(String? value) {
    for (final a in AgentType.values) {
      if (a.wire == value) return a;
    }
    return AgentType.unknown;
  }
}

/// The Advocate agent's forensic verdict on a single billing cycle.
///
/// This is the physics sanity check, not the arithmetic one: [discomBillingError]
/// is the only classification that supports a grievance, because it is the only
/// one where the roof demonstrably produced what the meter recorded and the
/// DISCOM still under-credited it. The hardware classifications exist so the app
/// never files a petition over the user's own inverter tripping.
enum AnomalyClass {
  /// Physics agrees with the meter; the bill does not. Dispute-eligible.
  discomBillingError('DISCOM_BILLING_ERROR'),

  /// Irradiance was available but the meter recorded no export — the fault is
  /// on the user's side of the connection.
  inverterTripOrHardwareFault('INVERTER_TRIP_OR_HARDWARE_FAULT'),

  /// The reading cannot be reconciled with physics in either direction.
  meterDefect('METER_DEFECT'),

  /// Meter and bill agree within tolerance.
  none('NONE'),

  unknown('UNKNOWN');

  const AnomalyClass(this.wire);
  final String wire;

  static AnomalyClass fromWire(String? value) {
    for (final a in AnomalyClass.values) {
      if (a.wire == value) return a;
    }
    return AnomalyClass.unknown;
  }

  /// Only a proven billing error justifies a statutory petition. Hardware faults
  /// and meter defects are real problems, but they are not the DISCOM's to answer.
  bool get isDisputable => this == AnomalyClass.discomBillingError;
}

/// Where a billing cycle stands in the audit lifecycle.
enum LedgerStatus {
  /// Meter and bill reconcile.
  matched('MATCHED'),

  /// A shortfall is logged but no petition has been filed.
  underCredited('UNDER_CREDITED'),

  /// A CGRF petition has been generated and submitted for this cycle.
  disputeFiled('DISPUTE_FILED'),

  /// Awaiting one of the two inputs — the row is incomplete, not clean.
  awaitingEvidence('AWAITING_EVIDENCE');

  const LedgerStatus(this.wire);
  final String wire;

  static LedgerStatus fromWire(String? value) {
    for (final s in LedgerStatus.values) {
      if (s.wire == value) return s;
    }
    return LedgerStatus.awaitingEvidence;
  }
}

/// Which of the two ingestion pathways produced a reading.
enum EvidenceKind {
  /// A photograph of the physical bi-directional meter — ground truth.
  meterPhoto('meter_photo'),

  /// A DISCOM bill, PDF or scan — the utility's own record.
  billDocument('bill_document');

  const EvidenceKind(this.wire);
  final String wire;

  static EvidenceKind fromWire(String? value) {
    for (final k in EvidenceKind.values) {
      if (k.wire == value) return k;
    }
    return EvidenceKind.meterPhoto;
  }
}

/// Shared severity used by the alerts feed. Alerts come from all three agents,
/// so they use the widest of the severity vocabularies.
enum AlertSeverity {
  info('info'),
  warning('warning'),
  critical('critical');

  const AlertSeverity(this.wire);
  final String wire;

  static AlertSeverity fromWire(String? value) {
    for (final s in AlertSeverity.values) {
      if (s.wire == value) return s;
    }
    return AlertSeverity.info;
  }
}
