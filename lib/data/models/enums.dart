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
