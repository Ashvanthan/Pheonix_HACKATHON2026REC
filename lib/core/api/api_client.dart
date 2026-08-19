import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

/// The one place in SolarNexus that speaks HTTP.
///
/// CLAUDE.md Section 3 forbids raw HTTP anywhere else: screens depend on
/// repositories, repositories depend on this client. It owns the `/api/v1`
/// prefix, the bearer token, and the translation of every transport failure
/// into an [ApiException].
class ApiClient {
  ApiClient({Dio? dio, String? baseUrl})
      : _dio = dio ?? Dio(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl {
    _configure();
  }

  final Dio _dio;
  String _baseUrl;

  /// Supplied by the auth layer. Kept as a callback rather than a stored string
  /// so a refreshed Supabase token is picked up without rebuilding the client.
  String? Function()? _tokenProvider;

  void _configure() {
    _dio.options = BaseOptions(
      baseUrl: '${_normalizeBase(_baseUrl)}${AppConfig.apiVersionPrefix}',
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
      // Let non-2xx reach the error path so ApiException handles every code.
      validateStatus: (status) => status != null && status >= 200 && status < 300,
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _tokenProvider?.call();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['Accept'] = 'application/json';
          return handler.next(options);
        },
      ),
    );

    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          request: false,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
          logPrint: (obj) => debugPrint('[api] $obj'),
        ),
      );
    }
  }

  static String _normalizeBase(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  /// Points the client at a different backend at runtime, so the settings
  /// screen can switch between a laptop and a deployed server without a
  /// restart. Per Section 21, changing this URL is the only step needed to move
  /// from mock to live.
  void updateBaseUrl(String url) {
    _baseUrl = url;
    _dio.options.baseUrl = '${_normalizeBase(url)}${AppConfig.apiVersionPrefix}';
  }

  String get baseUrl => _baseUrl;

  void setTokenProvider(String? Function()? provider) {
    _tokenProvider = provider;
  }

  /// GET returning a JSON object.
  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return _asJsonObject(response.data);
    });
  }

  /// GET returning a JSON array. Tolerates a backend that wraps the list in an
  /// envelope under `items`, `data` or `results`, which is a common FastAPI
  /// pagination shape.
  Future<List<Map<String, dynamic>>> getJsonList(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return _asJsonArray(response.data);
    });
  }

  /// POST returning a JSON object.
  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        path,
        data: body,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return _asJsonObject(response.data);
    });
  }

  /// POSTs a file as multipart form data, returning the parsed JSON object.
  ///
  /// Used by the two ingestion pathways. Bytes are passed in rather than a
  /// path so a camera capture, a picked file and a web upload all take the same
  /// route — on web there is no filesystem path to open.
  Future<Map<String, dynamic>> postFile(
    String path, {
    required Uint8List bytes,
    required String filename,
    String field = 'file',
    Map<String, dynamic>? fields,
    CancelToken? cancelToken,
    void Function(int sent, int total)? onProgress,
  }) async {
    return _guard(() async {
      final form = FormData.fromMap({
        ...?fields,
        field: MultipartFile.fromBytes(bytes, filename: filename),
      });

      final response = await _dio.post<dynamic>(
        path,
        data: form,
        cancelToken: cancelToken,
        onSendProgress: onProgress,
        // Vision and PDF pipelines are slower than a JSON read, so the default
        // receive timeout would abort a perfectly healthy extraction.
        options: Options(
          contentType: 'multipart/form-data',
          receiveTimeout: AppConfig.uploadTimeout,
        ),
      );
      return _asJsonObject(response.data);
    });
  }

  static Map<String, dynamic> _asJsonObject(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    throw ApiException.malformed('Expected a JSON object, got ${data.runtimeType}');
  }

  static List<Map<String, dynamic>> _asJsonArray(Object? data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList(growable: false);
    }
    if (data is Map) {
      final map = data.cast<String, dynamic>();
      for (final key in const ['items', 'data', 'results', 'alerts']) {
        final nested = map[key];
        if (nested is List) {
          return nested
              .whereType<Map>()
              .map((e) => e.cast<String, dynamic>())
              .toList(growable: false);
        }
      }
    }
    throw ApiException.malformed('Expected a JSON array, got ${data.runtimeType}');
  }

  /// Funnels every failure into [ApiException] so callers above this layer
  /// never see a [DioException].
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException.malformed(e);
    }
  }
}
