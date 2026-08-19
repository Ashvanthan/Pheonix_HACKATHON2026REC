import 'package:dio/dio.dart';

import '../../data/models/json_utils.dart';

/// Machine-readable failure kinds the UI can branch on.
///
/// Screens select copy and recovery affordances from this enum, never from the
/// backend's `message` string, so Tamil and English stay in step and a stack
/// trace can never reach the user (CLAUDE.md Section 12).
enum ApiErrorKind {
  network,
  timeout,
  badRequest,
  unauthenticated,
  unauthorized,
  notFound,
  validation,
  serviceUnavailable,
  unknown,
}

/// The single error type the data layer throws. Every Dio failure and every
/// error-shaped response body is normalised into one of these.
class ApiException implements Exception {
  const ApiException({
    required this.kind,
    this.code,
    this.requestId,
    this.statusCode,
    this.debugMessage,
  });

  final ApiErrorKind kind;

  /// The backend's stable `error.code`, e.g. `WEATHER_SERVICE_UNAVAILABLE`.
  final String? code;

  /// `error.request_id`, shown only in developer-facing surfaces.
  final String? requestId;

  final int? statusCode;

  /// Never rendered to users — for logs and the settings diagnostics panel.
  final String? debugMessage;

  /// Whether retrying the same request could plausibly succeed.
  bool get isRetryable =>
      kind == ApiErrorKind.network ||
      kind == ApiErrorKind.timeout ||
      kind == ApiErrorKind.serviceUnavailable;

  /// True when the user must authenticate before anything else will work.
  bool get requiresAuth => kind == ApiErrorKind.unauthenticated;

  static ApiErrorKind _kindForStatus(int? status) {
    switch (status) {
      case 400:
        return ApiErrorKind.badRequest;
      case 401:
        return ApiErrorKind.unauthenticated;
      case 403:
        return ApiErrorKind.unauthorized;
      case 404:
        return ApiErrorKind.notFound;
      case 422:
        return ApiErrorKind.validation;
      case 503:
        return ApiErrorKind.serviceUnavailable;
      default:
        return ApiErrorKind.unknown;
    }
  }

  /// Builds an [ApiException] from a Dio failure, preferring the backend's own
  /// error envelope when the response carries one.
  factory ApiException.fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          kind: ApiErrorKind.timeout,
          debugMessage: e.message,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        if (e.response == null) {
          return ApiException(
            kind: ApiErrorKind.network,
            debugMessage: e.message,
          );
        }
        break;
      case DioExceptionType.cancel:
        return ApiException(
          kind: ApiErrorKind.unknown,
          debugMessage: 'Request cancelled',
        );
      case DioExceptionType.badCertificate:
        return ApiException(
          kind: ApiErrorKind.network,
          debugMessage: 'Bad certificate',
        );
      case DioExceptionType.badResponse:
        break;
    }

    final status = e.response?.statusCode;
    final envelope = asMap(asMap(e.response?.data)['error']);

    return ApiException(
      kind: _kindForStatus(status),
      code: asStringOrNull(envelope['code']),
      requestId: asStringOrNull(envelope['request_id']),
      statusCode: status,
      debugMessage: asStringOrNull(envelope['message']) ?? e.message,
    );
  }

  /// For failures that are not transport errors, such as a body that parses but
  /// does not match the contract.
  factory ApiException.malformed(Object error) => ApiException(
        kind: ApiErrorKind.unknown,
        code: 'MALFORMED_RESPONSE',
        debugMessage: error.toString(),
      );

  @override
  String toString() =>
      'ApiException(${kind.name}, code: $code, status: $statusCode)';
}
