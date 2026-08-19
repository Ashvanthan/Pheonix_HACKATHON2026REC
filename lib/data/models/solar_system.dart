import 'json_utils.dart';

/// The user's installation, surfaced through the API from `solar_systems`
/// (CLAUDE.md Section 8). Frontend never reads the table directly.
class SolarSystem {
  const SolarSystem({
    required this.capacityKw,
    this.id,
    this.name,
    this.inverterModel,
    this.batteryCapacityKwh,
    this.locationLabel,
    this.tariffInr,
  });

  final String? id;
  final String? name;

  /// System DC capacity in kW.
  final double capacityKw;

  final String? inverterModel;
  final double? batteryCapacityKwh;
  final String? locationLabel;

  /// Per-kWh tariff in INR, when the backend exposes it.
  final double? tariffInr;

  factory SolarSystem.fromJson(Map<String, dynamic> json) {
    return SolarSystem(
      id: asStringOrNull(json['id']),
      name: asStringOrNull(json['name']),
      capacityKw: asDouble(json['capacity_kw']),
      inverterModel: asStringOrNull(json['inverter_model']),
      batteryCapacityKwh: asDoubleOrNull(json['battery_capacity_kwh']),
      locationLabel:
          asStringOrNull(json['location_label'] ?? json['location']),
      tariffInr: asDoubleOrNull(json['tariff_inr']),
    );
  }

  bool get hasBattery =>
      batteryCapacityKwh != null && batteryCapacityKwh! > 0;
}
