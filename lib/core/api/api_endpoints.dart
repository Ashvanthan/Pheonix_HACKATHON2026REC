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

  static const String forecast7Day = '/forecast/7day';
  static const String forecastHistory = '/forecast/history';

  static const String advocateCurrent = '/advocate/current';
  static const String advocateAnalyze = '/advocate/analyze';

  static const String alerts = '/alerts';

  static const String reportsWeekly = '/reports/weekly';
  static const String reportsMonthly = '/reports/monthly';
}
