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

  /// Twelve months of meter-versus-bill evidence.
  ///
  /// The story is deliberately the common real one: the DISCOM credits
  /// correctly for most of the year, then a meter-reading entry drifts and
  /// three recent cycles come up short — enough to cross a dispute threshold
  /// without looking like every month is broken, which would read as a bug in
  /// the app rather than a billing error.
  static List<Map<String, dynamic>> auditLedger() {
    final now = DateTime.now();

    // meter export, billed credit, expected physics yield, billed import.
    //
    // The fourth column is the DISCOM's import register — the input the amount
    // payable is computed from. The last row reproduces the reference cycle
    // exactly: import 195, credited 120 -> 75 net billed units.
    const rows = <List<double>>[
      [128.0, 128.0, 131.0, 210.0],
      [142.0, 142.0, 145.0, 205.0],
      [155.0, 155.0, 158.0, 198.0],
      [168.0, 168.0, 170.0, 190.0],
      [174.0, 174.0, 176.0, 186.0],
      [161.0, 161.0, 164.0, 192.0],
      [118.0, 118.0, 121.0, 214.0],
      [96.0, 96.0, 99.0, 226.0],
      [104.0, 104.0, 107.0, 220.0],
      // The drift begins — physics still agrees with the meter, so the gap is
      // the utility's, not the roof's.
      [126.0, 114.0, 129.0, 208.0],
      [138.0, 121.0, 141.0, 202.0],
      [165.0, 120.0, 168.0, 195.0],
    ];

    const monthNames = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];

    return List.generate(rows.length, (i) {
      // i == 0 is the oldest of the twelve; the newest is last month.
      final monthsBack = rows.length - i;
      final start = DateTime(now.year, now.month - monthsBack, 1);
      final meter = rows[i][0];
      final billed = rows[i][1];
      final expected = rows[i][2];
      final importUnits = rows[i][3];
      final gap = meter - billed;
      final underCredited = gap > 0.05;

      // The DISCOM's four-step sum, on the CREDITED export — never the meter's.
      // A cycle's `under_credited_units` sits beside the total, never inside
      // it: the utility's demand stands until a grievance succeeds.
      const rate = 4.5;
      const sanctionedLoadKw = 4.0;
      const fixedChargePerKw = 100.0;
      final netBilledUnits = (importUnits - billed).clamp(0.0, double.infinity);
      final energyCharge =
          double.parse((netBilledUnits * rate).toStringAsFixed(2));
      const fixedCharges = sanctionedLoadKw * fixedChargePerKw;

      return {
        'id': 'ledger_${start.year}_${start.month.toString().padLeft(2, '0')}',
        'period_start': _isoDate(start),
        'period_label': '${monthNames[start.month - 1]} ${start.year}',
        'meter_export_kwh': meter,
        'billed_credit_kwh': billed,
        'expected_yield_kwh': expected,
        'tariff_inr': rate,
        'billed_import_kwh': importUnits,
        'net_billed_kwh': netBilledUnits,
        'sanctioned_load_kw': sanctionedLoadKw,
        'import_units': importUnits,
        'export_units_credited': billed,
        'net_billed_units': netBilledUnits,
        'energy_rate_inr': rate,
        'energy_charge_inr': energyCharge,
        'fixed_charges_inr': fixedCharges,
        'total_amount_payable_inr':
            double.parse((energyCharge + fixedCharges).toStringAsFixed(2)),
        'under_credited_units': double.parse(gap.toStringAsFixed(3)),
        'status': underCredited ? 'UNDER_CREDITED' : 'MATCHED',
        'anomaly_class': underCredited ? 'DISCOM_BILLING_ERROR' : 'NONE',
        'meter_photo_url': 'https://example.invalid/evidence/meter_$monthsBack.jpg',
        'bill_document_url': 'https://example.invalid/evidence/bill_$monthsBack.pdf',
        'captured_at': _isoTimestamp(
          DateTime(start.year, start.month, 2, 9, 14).toUtc(),
        ),
        'consumer_account_no': '11-223-4455-6677',
      };
    });
  }

  static Map<String, dynamic> audit() {
    final ledger = auditLedger();

    final under = ledger.where((r) {
      final gap = (r['meter_export_kwh'] as double) -
          (r['billed_credit_kwh'] as double);
      return gap > 0.05;
    }).toList();

    final totalKwh = under.fold<double>(
      0,
      (sum, r) =>
          sum +
          (r['meter_export_kwh'] as double) -
          (r['billed_credit_kwh'] as double),
    );

    return {
      'agent_type': 'advocate',
      'status': under.isEmpty ? 'verified' : 'discrepancy',
      // At the ledger rows' own rate, so the headline figure and the per-row
      // loss figures beneath it are derived from the same number.
      'recoverable_inr': double.parse((totalKwh * 4.5).toStringAsFixed(2)),
      'under_credited_months': under.length,
      'total_discrepancy_kwh': double.parse(totalKwh.toStringAsFixed(1)),
      'dispute_ready': under.length >= 2,
      'dispute_threshold_months': 2,
      'latest_anomaly_class':
          under.isEmpty ? 'NONE' : 'DISCOM_BILLING_ERROR',
      'discom_name': 'TANGEDCO',
      'consumer_account_no': '11-223-4455-6677',
      'capacity_kw': 5.0,
      'tariff_inr': 4.5,
      'generated_at': _isoTimestamp(DateTime.now().toUtc()),
      'entries': ledger,
    };
  }

  /// What the OCR pipeline returns for a meter photograph.
  ///
  /// Confidence sits just below the "ask the user to check" threshold on
  /// purpose, so the demo exercises the correction path rather than the happy
  /// one — seven-segment misreads are the normal case, not the exception.
  static Map<String, dynamic> meterExtraction() => {
        'kind': 'meter_photo',
        'export_kwh': 132.4,
        'import_kwh': 486.2,
        'confidence': 0.78,
        'captured_at': _isoTimestamp(DateTime.now().toUtc()),
        'preview_url': 'https://example.invalid/evidence/meter_latest.jpg',
        'warning': 'Glare on the display — please confirm the export reading.',
      };

  /// What the document parser returns for a DISCOM bill.
  static Map<String, dynamic> billExtraction() {
    final now = DateTime.now();
    const monthNames = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final prev = DateTime(now.year, now.month - 1, 1);

    return {
      'kind': 'bill_document',
      'consumer_account_no': '11-223-4455-6677',
      'period_label': '${monthNames[prev.month - 1]} ${prev.year}',
      'billing_cycle': 'Bi-monthly',
      'credited_kwh': 105.0,
      'billed_import_kwh': 318.0,
      'net_billed_kwh': 213.0,
      'tariff_inr': 6.5,
      'confidence': 0.96,
      'preview_url': 'https://example.invalid/evidence/bill_latest.pdf',
    };
  }

  static Map<String, dynamic> petition() {
    final summary = audit();
    final entries = (summary['entries'] as List).cast<Map<String, dynamic>>();
    final disputable = entries
        .where((r) => r['status'] == 'UNDER_CREDITED')
        .toList();

    final kwh = disputable.fold<double>(
      0,
      (s, r) =>
          s +
          (r['meter_export_kwh'] as double) -
          (r['billed_credit_kwh'] as double),
    );

    return {
      'id': 'petition_draft_01',
      'reference_no': 'CGRF/TN/2026/00417',
      'generated_at': _isoTimestamp(DateTime.now().toUtc()),
      'claimed_kwh': double.parse(kwh.toStringAsFixed(1)),
      'claimed_inr': double.parse((kwh * 6.5).toStringAsFixed(2)),
      'periods_covered':
          disputable.map((r) => r['period_label'] as String).toList(),
      'forum_name': 'Consumer Grievance Redressal Forum — TANGEDCO, Coimbatore',
      'portal_url': 'https://www.tnebnet.org/awp/grievance',
      'pdf_url': 'https://example.invalid/petitions/draft_01.pdf',
      'legal_basis': [
        'Section 42(5), Electricity Act, 2003 — constitution of the forum and '
            'the consumer\'s right to redressal of grievances.',
        'TNERC (Grid Interactive Solar PV Energy Generating Systems) '
            'Regulations — settlement of exported energy credits.',
        'Section 62(6), Electricity Act, 2003 — refund with interest where a '
            'licensee has recovered in excess of the approved tariff.',
      ],
      // Deliberately mixed present/missing. The petition sheet only offers its
      // upload and account-number controls for attachments it does NOT have,
      // so a fixture claiming everything is already attached would hide those
      // controls entirely in mock mode and make the flow untestable without a
      // live backend.
      'attachments': [
        {
          'label': 'Net-meter photographs with EXIF timestamps',
          'is_present': false,
          'detail': 'No photograph attached yet',
          'kind': 'meter_photo',
        },
        {
          'label': 'DISCOM bill copies for the disputed cycles',
          'is_present': true,
          'detail': '${disputable.length} PDF documents',
          'kind': 'bill_document',
        },
        {
          'label': 'Consumer account number',
          'is_present': false,
          'detail': 'Not yet captured from a bill upload.',
          'kind': 'account_number',
        },
        {
          'label': '12-month meter-versus-bill audit table',
          'is_present': true,
          'detail': 'Generated ${_isoDate(DateTime.now())}',
        },
        {
          'label': 'Physics-simulated generation report',
          'is_present': true,
          'detail': 'pvlib digital twin, 5 kW system',
        },
      ],
      'preview_text':
          'To the Consumer Grievance Redressal Forum, TANGEDCO — Coimbatore.\n\n'
              'I am a registered rooftop solar prosumer under consumer account '
              '11-223-4455-6677, operating a 5 kW grid-connected system with an '
              'approved net-metering arrangement.\n\n'
              'On verification of my bi-directional meter readings against the '
              'export credits shown on the bills issued to me, the units credited '
              'fall short of the units actually exported for '
              '${disputable.length} consecutive billing cycles. The shortfall '
              'totals ${kwh.toStringAsFixed(1)} kWh, valued at '
              '₹${(kwh * 6.5).toStringAsFixed(2)} at the applicable tariff.\n\n'
              'Independent simulation of expected generation for the same periods '
              'is consistent with the meter readings, which establishes that the '
              'shortfall arises in the billing record and not in the generating '
              'system.\n\n'
              'I request retroactive adjustment of the shortfall credit, together '
              'with interest for the period of delay, and correction of the '
              'meter-reading entry process that gave rise to it.',
    };
  }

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
