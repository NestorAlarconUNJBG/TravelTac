import 'dart:convert';
import 'dart:io';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart'
    as vector_renderer;

import 'data/public_catalog_repository.dart';
import 'data/offline_package_manager.dart';
import 'data/review_repository.dart';
import 'data/usage_statistics_repository.dart';
import 'models/poi.dart';
import 'utils/offline_asset_store.dart';
import 'utils/poi_geofence_tracker.dart';

export 'models/poi.dart';

part 'app/app_shell.dart';
part 'data/sample_pois.dart';
part 'features/home_page.dart';
part 'features/explore_page.dart';
part 'features/map_page.dart';
part 'features/downloads_preferences.dart';
part 'widgets/shared_widgets.dart';
part 'features/poi_detail_page.dart';
part 'utils/poi_display_helpers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  CatalogRepository? catalogRepository;
  ReviewRepository? reviewRepository;
  UsageStatisticsRepository? usageStatisticsRepository;
  String? configurationError;

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    configurationError =
        'Configura SUPABASE_URL y SUPABASE_ANON_KEY para cargar el catálogo.';
  } else {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
    catalogRepository = SupabaseCatalogRepository(Supabase.instance.client);
    reviewRepository = SupabaseReviewRepository(Supabase.instance.client);
    usageStatisticsRepository = UsageStatisticsRepository(
      Supabase.instance.client,
    );
  }

  runApp(
    TravelTacApp(
      catalogRepository: catalogRepository,
      reviewRepository: reviewRepository,
      usageStatisticsRepository: usageStatisticsRepository,
      catalogConfigurationError: configurationError,
    ),
  );
}
