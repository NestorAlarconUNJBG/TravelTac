part of '../main.dart';

const _samplePois = [
  Poi(
    id: 'sample-miculla',
    name: 'Complejo Arqueológico de Miculla',
    category: 'Arqueología',
    location: 'Pachía · 22 km de Tacna',
    description:
        'Un paisaje de petroglifos, caminos antiguos y formaciones naturales '
        'que conserva parte de la memoria de los pueblos del valle.',
    icon: Icons.landscape_rounded,
    color: _clay,
    latitude: -17.941,
    longitude: -70.112,
    featured: true,
  ),
  Poi(
    id: 'sample-alto-alianza',
    name: 'Monumento al Alto de la Alianza',
    category: 'Historia',
    location: 'Ciudad de Tacna',
    description:
        'Un espacio de memoria dedicado a quienes participaron en la batalla '
        'del Campo de la Alianza.',
    icon: Icons.account_balance_rounded,
    color: _ochre,
    latitude: -18.027,
    longitude: -70.252,
  ),
  Poi(
    id: 'sample-catedral',
    name: 'Catedral de Tacna',
    category: 'Arquitectura',
    location: 'Centro histórico · Tacna',
    description:
        'Un hito arquitectónico de la ciudad, situado frente a la plaza '
        'principal de Tacna.',
    icon: Icons.church_rounded,
    color: _clayDark,
    latitude: -18.014,
    longitude: -70.253,
  ),
];

List<Poi> filterPoisByProximity(
  Iterable<Poi> pois, {
  required double latitude,
  required double longitude,
  required double radiusKm,
}) {
  final nearby = pois.where((poi) {
    return distanceToPoiKm(poi, latitude: latitude, longitude: longitude) <=
        radiusKm;
  }).toList();
  nearby.sort(
    (first, second) =>
        distanceToPoiKm(
          first,
          latitude: latitude,
          longitude: longitude,
        ).compareTo(
          distanceToPoiKm(second, latitude: latitude, longitude: longitude),
        ),
  );
  return nearby;
}

double distanceToPoiKm(
  Poi poi, {
  required double latitude,
  required double longitude,
}) =>
    Geolocator.distanceBetween(
      latitude,
      longitude,
      poi.latitude,
      poi.longitude,
    ) /
    1000;
