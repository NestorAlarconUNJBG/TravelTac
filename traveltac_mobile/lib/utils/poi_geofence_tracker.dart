import 'package:geolocator/geolocator.dart';

import '../models/poi.dart';

class PoiGeofenceTracker {
  final Set<String> _insidePoiIds = {};

  List<Poi> update({
    required Iterable<Poi> pois,
    required double latitude,
    required double longitude,
  }) {
    final enteredPois = <Poi>[];
    final currentPoiIds = <String>{};

    for (final poi in pois) {
      currentPoiIds.add(poi.id);
      final distance = Geolocator.distanceBetween(
        latitude,
        longitude,
        poi.latitude,
        poi.longitude,
      );
      if (distance <= poi.geofenceRadiusMeters) {
        if (_insidePoiIds.add(poi.id)) enteredPois.add(poi);
      } else {
        _insidePoiIds.remove(poi.id);
      }
    }
    _insidePoiIds.removeWhere((id) => !currentPoiIds.contains(id));

    return enteredPois;
  }
}
