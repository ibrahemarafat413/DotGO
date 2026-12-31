import '../services/location_service.dart';
import '../utils/format.dart';
import 'areas.dart';

/// A place the user chose: either an area from the list, or an exact point
/// (GPS or a pin on the map). An exact point still knows its nearest area, so
/// search keeps working by area.
class Spot {
  const Spot._(this.area, this.lat, this.lng, this.exact);

  factory Spot.area(Area a) => Spot._(a, a.lat, a.lng, false);

  /// Throws an [AppException] when the point is outside the areas we serve.
  factory Spot.at(double lat, double lng) {
    final area = nearestArea(lat, lng);
    if (distanceKm(lat, lng, area.lat, area.lng) > maxKmFromArea) {
      throw AppException('This place is outside the areas Dot Go covers (Amman and Zarqa).');
    }
    return Spot._(area, lat, lng, true);
  }

  static const maxKmFromArea = 12.0;

  final Area area;
  final double lat;
  final double lng;
  final bool exact;

  /// The point to store, or null when only an area was chosen.
  GeoPos? get point => exact ? (lat: lat, lng: lng) : null;
  GeoPos get pos => (lat: lat, lng: lng);
  String get label => exact ? '${area.name} · exact point' : area.name;
}
