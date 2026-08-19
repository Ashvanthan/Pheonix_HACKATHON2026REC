import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../core/config/app_config.dart';
import '../data/repositories/hybrid_solar_repository.dart';
import '../data/repositories/mock_solar_repository.dart';
import '../data/repositories/solar_repository.dart';

/// Injected once at startup in `main()` so the rest of the tree can read
/// preferences synchronously.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override in main()'),
);

/// Persisted settings that must survive a restart.
/// The locale key lives on [LocaleController] alongside the state it owns.
class _PrefKeys {
  static const baseUrl = 'settings.base_url';
  static const useMock = 'settings.use_mock';
}

/// Whether the app serves fixtures or calls FastAPI.
///
/// Seeded from the `USE_MOCK_DATA` dart-define but overridable at runtime, so a
/// demo can be switched to the live backend from the settings screen without a
/// rebuild.
class DataSourceController extends StateNotifier<bool> {
  DataSourceController(this._prefs)
      : super(_prefs.getBool(_PrefKeys.useMock) ?? AppConfig.useMockData);

  final SharedPreferences _prefs;

  Future<void> setUseMock(bool value) async {
    state = value;
    await _prefs.setBool(_PrefKeys.useMock, value);
  }
}

final dataSourceProvider =
    StateNotifierProvider<DataSourceController, bool>((ref) {
  return DataSourceController(ref.watch(sharedPreferencesProvider));
});

/// The configured backend URL. Section 21 requires that changing this is the
/// only step needed to move from mock to a real server.
class BaseUrlController extends StateNotifier<String> {
  BaseUrlController(this._prefs)
      : super(_prefs.getString(_PrefKeys.baseUrl) ?? AppConfig.apiBaseUrl);

  final SharedPreferences _prefs;

  Future<void> setBaseUrl(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    state = trimmed;
    await _prefs.setString(_PrefKeys.baseUrl, trimmed);
  }
}

final baseUrlProvider =
    StateNotifierProvider<BaseUrlController, String>((ref) {
  return BaseUrlController(ref.watch(sharedPreferencesProvider));
});

/// The single HTTP client. Rebuilt only when the base URL changes.
final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(baseUrl: ref.watch(baseUrlProvider));
  ref.onDispose(() => client.setTokenProvider(null));
  return client;
});

/// Resolves to the mock or live repository. Every screen depends on this, never
/// on a concrete implementation, which is what makes the switch a no-op for the
/// UI layer.
///
/// The "live" side is [HybridSolarRepository], not a fully-live one: only the
/// Performance Agent has a working backend today. When the Forecast and
/// Advocate backends land, they get folded into that class one method at a
/// time — this provider does not need to change again for that.
final solarRepositoryProvider = Provider<SolarRepository>((ref) {
  final useMock = ref.watch(dataSourceProvider);
  if (useMock) {
    if (kDebugMode) {
      debugPrint('[solarnexus] serving mock fixtures');
    }
    // Not const: the mock repository holds session state so a reading committed
    // during a demo survives to the next screen.
    return MockSolarRepository();
  }
  if (kDebugMode) {
    debugPrint(
      '[solarnexus] Performance is live; Forecast/Advocate/Dashboard/Alerts '
      'still serve mock fixtures until their backends exist',
    );
  }
  return HybridSolarRepository(ref.watch(apiClientProvider));
});
