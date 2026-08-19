/// Build-time configuration for SolarNexus.
///
/// Every value here comes from `--dart-define` so the same binary can point at
/// mock mode, a laptop running FastAPI, or production by changing one flag.
/// Per CLAUDE.md Section 13, Flutter only ever receives public/anon config —
/// the Supabase service-role key and the LLM key stay on the backend.
class AppConfig {
  const AppConfig._();

  /// Base URL of the FastAPI server, without the `/api/v1` suffix.
  ///
  /// The API client appends the versioned prefix itself so the version lives in
  /// exactly one place.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// When true the app serves fixture responses shaped exactly like the
  /// production schemas (CLAUDE.md Section 17) instead of calling the network.
  ///
  /// Defaults to true so the app is runnable before the backend exists. Switch
  /// it off with `--dart-define=USE_MOCK_DATA=false` once FastAPI is reachable.
  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: true,
  );

  /// Artificial latency for mock responses, so loading states are exercised
  /// during development rather than flashing past.
  static const int mockLatencyMs = int.fromEnvironment(
    'MOCK_LATENCY_MS',
    defaultValue: 450,
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 20);

  /// Ingestion uploads run OCR or PDF parsing server-side, which takes longer
  /// than a JSON read. Aborting one of those at 20s would fail requests that
  /// were about to succeed.
  static const Duration uploadTimeout = Duration(seconds: 60);

  static const String apiVersionPrefix = '/api/v1';

  static const String appVersion = '0.1.0';

  /// Supabase is optional during frontend development; auth falls back to a
  /// local demo session when it is not configured.
  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
