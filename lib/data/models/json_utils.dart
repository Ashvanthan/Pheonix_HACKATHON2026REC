/// Defensive readers for backend JSON.
///
/// FastAPI serialises a Pydantic `float` that happens to hold a whole number as
/// an `int`, so every numeric field must tolerate both. These helpers keep that
/// handling out of the model constructors.
library;

double? asDoubleOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

double asDouble(Object? value, {double fallback = 0}) =>
    asDoubleOrNull(value) ?? fallback;

int? asIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value);
  return null;
}

int asInt(Object? value, {int fallback = 0}) => asIntOrNull(value) ?? fallback;

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

String asString(Object? value, {String fallback = ''}) =>
    asStringOrNull(value) ?? fallback;

bool asBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value.toLowerCase() == 'true';
  return fallback;
}

/// Parses an ISO-8601 timestamp, keeping the offset the backend sent
/// (`+05:30` in the contract examples) rather than forcing UTC.
DateTime? asDateTimeOrNull(Object? value) {
  final raw = asStringOrNull(value);
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

/// Reads a nested object, returning an empty map rather than null so callers
/// can parse unconditionally.
Map<String, dynamic> asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const <String, dynamic>{};
}

/// Reads a list of objects, skipping any element that is not a JSON object.
List<Map<String, dynamic>> asMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((e) => e.cast<String, dynamic>())
      .toList(growable: false);
}
