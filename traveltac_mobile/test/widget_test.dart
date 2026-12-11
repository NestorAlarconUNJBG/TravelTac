import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:traveltac_mobile/data/public_catalog_repository.dart';
import 'package:traveltac_mobile/data/review_repository.dart';
import 'package:traveltac_mobile/data/usage_statistics_repository.dart';
import 'package:traveltac_mobile/main.dart';
import 'package:traveltac_mobile/utils/poi_geofence_tracker.dart';

const _testPois = [
  Poi(
    id: 'test-miculla',
    name: 'Complejo Arqueológico de Miculla',
    category: 'Arqueología',
    location: '(-17.9630, -70.0850)',
    description:
        'Un paisaje de petroglifos, caminos antiguos y formaciones naturales '
        'que conserva parte de la memoria de los pueblos del valle.',
    icon: Icons.account_balance_rounded,
    color: Color(0xFFA94F32),
    latitude: -17.963,
    longitude: -70.085,
  ),
  Poi(
    id: 'test-alianza',
    name: 'Monumento al Alto de la Alianza',
    category: 'Historia',
    location: '(-18.0110, -70.2530)',
    description: 'Un espacio histórico y conmemorativo en Tacna.',
    icon: Icons.history_edu_rounded,
    color: Color(0xFFC18A35),
    latitude: -18.011,
    longitude: -70.253,
  ),
  Poi(
    id: 'test-cathedral',
    name: 'Catedral de Tacna',
    category: 'Arquitectura',
    location: '(-18.0140, -70.2530)',
    description: 'Un hito arquitectónico en el centro histórico.',
    icon: Icons.church_rounded,
    color: Color(0xFF773A2B),
    latitude: -18.014,
    longitude: -70.253,
  ),
];

class _TestCatalogRepository implements CatalogRepository {
  @override
  Future<PublicCatalog> fetchCatalog() async => const PublicCatalog(
    categories: ['Arqueología', 'Historia', 'Arquitectura'],
    pois: _testPois,
  );
}

class _SinglePoiRepository implements CatalogRepository {
  @override
  Future<PublicCatalog> fetchCatalog() async => PublicCatalog(
    categories: const ['Cultura local'],
    pois: [
      Poi.fromSupabase(const {
        'id': 71,
        'nombre': 'Museo desde Supabase',
        'descripcion_corta': 'Una ficha servida desde el catálogo remoto.',
        'historia_completa': '',
        'latitud': -18.01,
        'longitud': -70.25,
      }, categoryName: 'Cultura local'),
    ],
  );
}

class _SiteEntranceRepository implements CatalogRepository {
  @override
  Future<PublicCatalog> fetchCatalog() async => const PublicCatalog(
    categories: [],
    pois: [
      Poi(
        id: '12',
        name: 'Otro atractivo',
        category: 'Historia',
        location: 'Tacna',
        description: 'Un lugar cercano.',
        icon: Icons.place,
        color: Colors.brown,
        latitude: -18.01,
        longitude: -70.25,
      ),
      Poi(
        id: '30',
        name: 'Entrada al sitio',
        category: 'Arqueología',
        location: 'Miculla',
        description: 'Ingreso principal al sitio arqueológico.',
        icon: Icons.place,
        color: Color(0xFFA94F32),
        latitude: -17.94,
        longitude: -70.11,
      ),
    ],
  );
}

class _TestReviewRepository implements ReviewRepository {
  String? submittedPoiId;
  String? submittedAuthorName;
  String? submittedComment;
  int? submittedRating;

  @override
  Future<List<PoiReview>> fetchApprovedReviews(String poiId) async => [
    PoiReview(
      authorName: 'Ana',
      rating: 4,
      comment: 'Buena visita.',
      createdAt: DateTime(2026, 12, 1),
    ),
  ];

  @override
  Future<void> submitReview({
    required String poiId,
    required String authorName,
    required int rating,
    required String comment,
  }) async {
    submittedPoiId = poiId;
    submittedAuthorName = authorName;
    submittedRating = rating;
    submittedComment = comment;
  }
}

class _TestUsageStatisticsRepository implements UsageStatisticsRepository {
  String? viewedPoiId;
  String? playedMultimediaId;

  @override
  Future<void> recordPoiView(String poiId) async {
    viewedPoiId = poiId;
  }

  @override
  Future<void> recordAudioPlayback(String multimediaId) async {
    playedMultimediaId = multimediaId;
  }
}

Widget _testApp({
  String? configurationError,
  ReviewRepository? reviewRepository,
  UsageStatisticsRepository? usageStatisticsRepository,
}) => TravelTacApp(
  catalogRepository: _TestCatalogRepository(),
  reviewRepository: reviewRepository,
  usageStatisticsRepository: usageStatisticsRepository,
  catalogConfigurationError: configurationError,
);

void main() {
  test('proximity filter returns POIs within radius ordered by distance', () {
    const near = Poi(
      id: 'near',
      name: 'Cercano',
      category: 'Historia',
      location: 'Tacna',
      description: '',
      icon: Icons.place,
      color: Colors.brown,
      latitude: -18.014,
      longitude: -70.253,
    );
    const far = Poi(
      id: 'far',
      name: 'Lejano',
      category: 'Historia',
      location: 'Pachía',
      description: '',
      icon: Icons.place,
      color: Colors.brown,
      latitude: -17.941,
      longitude: -70.112,
    );
    const originLatitude = -18.015;
    const originLongitude = -70.254;

    final sortedResults = filterPoisByProximity(
      const [far, near],
      latitude: originLatitude,
      longitude: originLongitude,
      radiusKm: 100,
    );

    expect(sortedResults, [near, far]);
    expect(
      filterPoisByProximity(
        const [far, near],
        latitude: originLatitude,
        longitude: originLongitude,
        radiusKm: 2,
      ),
      [near],
    );
    expect(
      distanceToPoiKm(
        near,
        latitude: originLatitude,
        longitude: originLongitude,
      ),
      lessThan(
        distanceToPoiKm(
          far,
          latitude: originLatitude,
          longitude: originLongitude,
        ),
      ),
    );
  });

  test('Supabase POI rows are mapped to searchable catalog entries', () {
    final poi = Poi.fromSupabase(
      const {
        'id': 42,
        'nombre': 'Atractivo remoto',
        'descripcion_corta': 'Descripción publicada.',
        'historia_completa': 'Historia completa.',
        'latitud': '-18.01',
        'longitud': '-70.25',
        'radio_geocerca_m': 125,
      },
      categoryName: 'Historia',
      mediaRows: const [
        {
          'id': 87,
          'tipo': 'audio',
          'url_storage': 'https://example.test/audioguia.mp3',
        },
      ],
    );

    expect(poi.id, '42');
    expect(poi.name, 'Atractivo remoto');
    expect(poi.category, 'Historia');
    expect(poi.description, 'Descripción publicada.');
    expect(poi.latitude, -18.01);
    expect(poi.longitude, -70.25);
    expect(poi.geofenceRadiusMeters, 125);
    expect(poi.audioMultimediaId, '87');
    expect(Poi.fromOfflineJson(poi.toOfflineJson()).audioMultimediaId, '87');
  });

  test('geofence tracker notifies once per entry and allows re-entry', () {
    const poi = Poi(
      id: 'geofence-test',
      name: 'Punto de prueba',
      category: 'Historia',
      location: 'Tacna',
      description: '',
      icon: Icons.place,
      color: Colors.brown,
      latitude: -18.014,
      longitude: -70.253,
      geofenceRadiusMeters: 100,
    );
    final tracker = PoiGeofenceTracker();

    expect(
      tracker.update(pois: const [poi], latitude: -18.014, longitude: -70.2525),
      [poi],
    );
    expect(
      tracker.update(pois: const [poi], latitude: -18.014, longitude: -70.2525),
      isEmpty,
    );
    expect(
      tracker.update(pois: const [poi], latitude: -18.014, longitude: -70.251),
      isEmpty,
    );
    expect(
      tracker.update(pois: const [poi], latitude: -18.014, longitude: -70.2525),
      [poi],
    );
  });

  testWidgets('Explore uses the catalog supplied by its repository', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TravelTacApp(catalogRepository: _SinglePoiRepository()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar').last);
    await tester.pumpAndSettle();

    expect(find.text('1 punto de interés'), findsOneWidget);
    expect(find.text('Museo desde Supabase'), findsOneWidget);
    expect(find.text('Cultura local'), findsOneWidget);
    expect(find.text('Complejo Arqueológico de Miculla'), findsNothing);
  });

  testWidgets('the splash screen appears before the home screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_testApp());

    expect(find.byKey(const Key('travel-tac-splash')), findsOneWidget);
    expect(find.text('Descubre Tacna'), findsNothing);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('travel-tac-splash')), findsNothing);
    expect(find.text('Descubre Tacna'), findsOneWidget);
  });

  testWidgets('home no longer shows a search box or its prompt', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-search')), findsNothing);
    expect(find.text('¿Qué te gustaría conocer?'), findsNothing);
  });

  testWidgets('home opens the explore tab and filters catalog POIs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('Descubre Tacna'), findsOneWidget);
    expect(find.text('Ajustes'), findsNothing);
    expect(find.text('¿Qué te gustaría conocer?'), findsNothing);
    expect(find.text('Un lugar para empezar'), findsOneWidget);
    expect(find.byKey(const Key('home-map-button')), findsOneWidget);
    expect(find.text('Historia'), findsOneWidget);
    expect(find.text('Arqueología'), findsOneWidget);
    expect(find.text('Arquitectura'), findsOneWidget);

    await tester.tap(find.text('Explorar').last);
    await tester.pumpAndSettle();

    expect(find.text('Explorar Tacna'), findsOneWidget);
    expect(find.byKey(const Key('explore-search')), findsOneWidget);
    expect(find.text('3 puntos de interés'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('explore-search')), 'Miculla');
    await tester.pumpAndSettle();

    expect(find.text('1 punto de interés'), findsOneWidget);
    expect(find.text('Complejo Arqueológico de Miculla'), findsOneWidget);
    expect(find.text('Monumento al Alto de la Alianza'), findsNothing);

    await tester.enterText(find.byKey(const Key('explore-search')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historia').first);
    await tester.pumpAndSettle();

    expect(find.text('1 punto de interés'), findsOneWidget);
    expect(find.text('Monumento al Alto de la Alianza'), findsOneWidget);
    expect(find.text('Complejo Arqueológico de Miculla'), findsNothing);
  });

  testWidgets('home loads recommendations and categories from its repository', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TravelTacApp(catalogRepository: _SinglePoiRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Museo desde Supabase'), findsOneWidget);
    expect(find.text('Cultura local'), findsOneWidget);
    expect(find.text('Complejo Arqueológico de Miculla'), findsNothing);

    await tester.tap(find.text('Cultura local').first);
    await tester.pumpAndSettle();
    expect(find.text('Explorar Tacna'), findsOneWidget);
    expect(find.text('Museo desde Supabase'), findsOneWidget);
  });

  testWidgets('home features the site entrance with POI ID 30', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TravelTacApp(catalogRepository: _SiteEntranceRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Un lugar para empezar'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-featured-poi-30')), findsOneWidget);
    expect(find.text('Entrada al sitio'), findsOneWidget);
  });

  testWidgets('home presents its map and quick category actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('Descubre Tacna'), findsOneWidget);
    expect(find.byKey(const Key('home-map-button')), findsOneWidget);
    expect(find.text('Historia'), findsOneWidget);
    expect(find.text('Arqueología'), findsOneWidget);
    expect(find.text('Arquitectura'), findsOneWidget);
  });

  testWidgets('a POI opens its detail page', (WidgetTester tester) async {
    final usageRepository = _TestUsageStatisticsRepository();
    await tester.pumpWidget(
      _testApp(usageStatisticsRepository: usageRepository),
    );
    await tester.pumpAndSettle();

    final featuredPoi = find.text('Complejo Arqueológico de Miculla').first;
    await tester.ensureVisible(featuredPoi);
    await tester.pumpAndSettle();
    await tester.tap(featuredPoi);
    await tester.pumpAndSettle();

    expect(find.text('Sobre este lugar'), findsOneWidget);
    expect(usageRepository.viewedPoiId, 'test-miculla');
    expect(
      find.text(
        'Un paisaje de petroglifos, caminos antiguos y '
        'formaciones naturales que conserva parte de la memoria de los pueblos '
        'del valle.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('map markers and offline page show the expected sections', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mapa').last);
    await tester.pumpAndSettle();
    expect(find.text('Mapa de Tacna'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

    final mapPin = find.byKey(
      const ValueKey('map-pin-Complejo Arqueológico de Miculla'),
    );
    await tester.tap(mapPin);
    await tester.pumpAndSettle();
    expect(find.text('Sobre este lugar'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Offline').last);
    await tester.pumpAndSettle();
    expect(find.text('Contenido offline'), findsOneWidget);
    expect(find.text('Puntos disponibles sin conexión (0)'), findsOneWidget);
    expect(find.text('Descargar para usar sin conexión'), findsOneWidget);
  });

  testWidgets('a POI loads approved reviews and submits new reviews', (
    WidgetTester tester,
  ) async {
    final reviewRepository = _TestReviewRepository();
    await tester.pumpWidget(_testApp(reviewRepository: reviewRepository));
    await tester.pumpAndSettle();

    final featuredPoi = find.text('Complejo Arqueológico de Miculla').first;
    await tester.ensureVisible(featuredPoi);
    await tester.pumpAndSettle();
    await tester.tap(featuredPoi);
    await tester.pumpAndSettle();

    final commentField = find.byKey(const Key('review-comment'));
    await tester.scrollUntilVisible(
      commentField,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('4/5 · Ana'), findsOneWidget);
    expect(find.text('Buena visita.\nPublicado el 01/12/2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Calificar 3 de 5'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('review-author-name')),
      'María López',
    );
    await tester.enterText(commentField, 'Un sitio muy interesante.');
    await tester.ensureVisible(find.text('Enviar reseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar reseña'));
    await tester.pumpAndSettle();

    expect(reviewRepository.submittedPoiId, 'test-miculla');
    expect(reviewRepository.submittedAuthorName, 'María López');
    expect(reviewRepository.submittedRating, 3);
    expect(reviewRepository.submittedComment, 'Un sitio muy interesante.');
    expect(
      find.text('Reseña enviada. Aparecerá cuando sea aprobada.'),
      findsOneWidget,
    );
    expect(find.text('4/5 · Ana'), findsOneWidget);
  });

  testWidgets('Explore reports catalog configuration failures', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TravelTacApp(
        catalogConfigurationError:
            'Configura SUPABASE_URL y SUPABASE_ANON_KEY.',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('catalog-error')), findsOneWidget);
    expect(
      find.text('Configura SUPABASE_URL y SUPABASE_ANON_KEY.'),
      findsOneWidget,
    );
    expect(find.text('Complejo Arqueológico de Miculla'), findsNothing);
  });
}
