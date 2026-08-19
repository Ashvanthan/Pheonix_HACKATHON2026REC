/// Fixture payloads for `APP_MODE=mock` (CLAUDE.md Section 17).
///
/// These are raw JSON maps, not constructed model objects, on purpose: they go
/// through the very same `fromJson` parsers the live backend responses use, so
/// building against mock mode genuinely exercises the contract. Field names,
/// units and enum values match Section 10 exactly.
library;

/// Dates are generated relative to now so the forecast always looks like "the
/// next seven days" rather than a fixed week in the past.
String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// India Standard Time, the offset used in the contract examples.
const Duration _ist = Duration(hours: 5, minutes: 30);

String _isoTimestamp(DateTime utc) {
  final local = utc.add(_ist);
  final date = _isoDate(local);
  final time = '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}:'
      '${local.second.toString().padLeft(2, '0')}';
  return '${date}T$time+05:30';
}

class MockFixtures {
  const MockFixtures._();

  static Map<String, dynamic> solarSystem() => {
        'id': 'sys_7c21',
        'name': 'Home rooftop',
        'capacity_kw': 5.0,
        'inverter_model': 'Delta RPI M6A',
        'battery_capacity_kwh': 5.0,
        'location_label': 'Coimbatore, Tamil Nadu',
        'tariff_inr': 6.5,
      };

  /// A soiling warning — the most instructive default state, since it exercises
  /// loss figures, a non-normal cause and an actionable recommendation.
  static Map<String, dynamic> performanceCurrent() => {
        'agent_type': 'performance',
        'status': 'warning',
        'cause': 'soiling',
        'confidence': 0.84,
        'performance_score': 78,
        'actual_power_kw': 2.31,
        'expected_power_kw': 2.78,
        'performance_ratio': 0.83,
        'energy_loss_kwh': 3.4,
        'financial_loss_inr': 22.10,
        'recommendation_code': 'CLEAN_PANELS',
        'timestamp': _isoTimestamp(DateTime.now().toUtc()),
        'model_version': 'perf-rf-1.0.0',
      };

  /// Fourteen days of history, trending down as dust accumulates and recovering
  /// after a wash, so the history chart shows a story rather than noise.
  static List<Map<String, dynamic>> performanceHistory() {
    final now = DateTime.now();
    const scores = [92, 91, 93, 90, 88, 87, 94, 92, 89, 86, 83, 81, 79, 78];
    const losses = [0.2, 0.3, 0.1, 0.5, 0.9, 1.1, 0.2, 0.4, 1.0, 1.6, 2.2, 2.7, 3.1, 3.4];

    return List.generate(scores.length, (i) {
      final day = now.subtract(Duration(days: scores.length - 1 - i));
      final score = scores[i];
      return {
        'agent_type': 'performance',
        'date': _isoDate(day),
        'performance_score': score,
        'performance_ratio': double.parse((score / 100 * 1.06).clamp(0.0, 1.0).toStringAsFixed(2)),
        'energy_loss_kwh': losses[i],
        'status': score >= 88
            ? 'normal'
            : score >= 75
                ? 'warning'
                : 'critical',
      };
    });
  }

  /// A shortfall week: a monsoon spell drops generation well under usage, which
  /// is the case the forecast screen exists to communicate.
  static Map<String, dynamic> forecast7Day() {
    final now = DateTime.now();
    const generation = [5.8, 4.9, 3.6, 5.2, 6.4, 7.1, 7.0];
    const cloud = [60, 72, 88, 65, 40, 22, 25];
    const ghi = [300, 250, 165, 285, 420, 540, 520];

    final total = generation.fold<double>(0, (a, b) => a + b);

    return {
      'agent_type': 'forecast',
      'severity': 'warning',
      'predicted_generation_kwh': double.parse(total.toStringAsFixed(1)),
      'historical_consumption_kwh': 75.0,
      'shortfall_kwh': double.parse((75.0 - total).toStringAsFixed(1)),
      'battery_capacity_kwh': 5.0,
      'forecast_period_days': 7,
      'daily_forecast': [
        for (var i = 0; i < generation.length; i++)
          {
            'date': _isoDate(now.add(Duration(days: i + 1))),
            'predicted_generation_kwh': generation[i],
            'cloud_cover_pct': cloud[i],
            'ghi_wm2': ghi[i],
          },
      ],
      'recommendation_code': 'REDUCE_USAGE_AND_PREPARE_BACKUP',
      'model_version': 'forecast-xgb-1.0.0',
    };
  }

  /// The contract example verbatim — a 15 kWh under-credit.
  static Map<String, dynamic> advocateCurrent() => {
        'agent_type': 'advocate',
        'status': 'discrepancy',
        'exported_kwh': 120.0,
        'credited_kwh': 105.0,
        'expected_credit_kwh': 120.0,
        'difference_kwh': 15.0,
        'financial_impact_inr': 97.50,
        'recommendation_code': 'REVIEW_BILL',
        'explanation':
            '15 kWh appears to be missing from the credited export.',
        'period_label': 'July 2026',
      };

  static List<Map<String, dynamic>> alerts() {
    final now = DateTime.now().toUtc();
    return [
      {
        'id': 'alert_001',
        'agent_type': 'performance',
        'severity': 'warning',
        'recommendation_code': 'CLEAN_PANELS',
        'created_at': _isoTimestamp(now.subtract(const Duration(hours: 2))),
        'title': 'Output down 17% since Tuesday',
        'message':
            'Dust build-up is the most likely cause. A wash should recover most of the loss.',
        'is_read': false,
      },
      {
        'id': 'alert_002',
        'agent_type': 'advocate',
        'severity': 'critical',
        'recommendation_code': 'REVIEW_BILL',
        'created_at': _isoTimestamp(now.subtract(const Duration(days: 1))),
        'title': '15 kWh missing from your July credit',
        'message':
            'You exported 120 kWh but were credited for 105 kWh — about ₹97.50.',
        'is_read': false,
      },
      {
        'id': 'alert_003',
        'agent_type': 'forecast',
        'severity': 'warning',
        'recommendation_code': 'REDUCE_USAGE_AND_PREPARE_BACKUP',
        'created_at': _isoTimestamp(now.subtract(const Duration(days: 2))),
        'title': 'Next week falls about 35 kWh short',
        'message':
            'Heavy cloud from Wednesday. Charge the battery early in the week.',
        'is_read': true,
      },
    ];
  }

  static Map<String, dynamic> dashboard() => {
        'system': solarSystem(),
        'current_power_kw': 2.31,
        'today_energy_kwh': 14.6,
        'performance': performanceCurrent(),
        'forecast': forecast7Day(),
        'advocate': advocateCurrent(),
        'alerts': alerts(),
        'generated_at': _isoTimestamp(DateTime.now().toUtc()),
      };
}
