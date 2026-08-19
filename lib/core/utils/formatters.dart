import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';

/// Number and date formatting for the fixed contract units.
///
/// The contract pins units (kW, kWh, INR, 0–1 ratios), so the only decision
/// left is precision, and it is made once here. Rupees use the Indian digit
/// grouping (`1,00,000`) rather than the western one.
class Fmt {
  const Fmt._();

  static final NumberFormat _oneDp = NumberFormat('#,##0.0');
  static final NumberFormat _twoDp = NumberFormat('#,##0.00');
  static final NumberFormat _int = NumberFormat('#,##0');
  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Power in kW, one decimal — matches the resolution of a real inverter feed.
  static String kw(double value) => _oneDp.format(value);

  /// Energy in kWh, one decimal.
  static String kwh(double value) => _oneDp.format(value);

  /// Energy where the figure is large enough that decimals are noise.
  static String kwhWhole(double value) => _int.format(value);

  /// Rupees with the ₹ symbol and Indian grouping.
  static String inr(double value) => _inr.format(value);

  /// Rupees without the symbol, for when the unit is shown separately.
  static String inrBare(double value) => _twoDp.format(value);

  /// A 0–1 ratio rendered as a whole percentage.
  static String ratioAsPercent(double ratio) =>
      '${_int.format((ratio * 100).round())}%';

  /// A value already expressed in percent.
  static String percent(double value) => '${_int.format(value.round())}%';

  static String integer(num value) => _int.format(value);

  /// Irradiance in W/m², always whole.
  static String wm2(double value) => _int.format(value.round());

  /// Weekday initial for chart axes, localized (`M`, `T`, … / `தி`, `செ`, …).
  static String weekdayShort(DateTime date, String localeName) =>
      DateFormat('EEE', localeName).format(date);

  /// Day-and-month for chart axes and list rows.
  static String dayMonth(DateTime date, String localeName) =>
      DateFormat('d MMM', localeName).format(date);

  /// Time of day, used for "as of" stamps.
  static String timeOfDay(DateTime date, String localeName) =>
      DateFormat.jm(localeName).format(date);

  /// A compact relative age ("just now", "2h ago") for freshness stamps.
  ///
  /// Falls back to an absolute date past a week, where relative phrasing stops
  /// being useful.
  static String relativeTime(
    DateTime timestamp,
    AppLocalizations l10n,
    String localeName,
  ) {
    final diff = DateTime.now().difference(timestamp);

    if (diff.inMinutes < 1) return l10n.timeJustNow;
    if (diff.inMinutes < 60) return l10n.timeMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.timeHoursAgo(diff.inHours);
    if (diff.inDays < 7) return l10n.timeDaysAgo(diff.inDays);
    return dayMonth(timestamp, localeName);
  }
}
