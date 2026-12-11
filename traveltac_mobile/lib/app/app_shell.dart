part of '../main.dart';

const _sand = Color(0xFFEEE0C2);
const _sandLight = Color(0xFFFBF5E7);
const _clay = Color(0xFFA94F32);
const _clayDark = Color(0xFF773A2B);
const _ochre = Color(0xFFC18A35);
const _charcoal = Color(0xFF38291F);
const _muted = Color(0xFF786858);
const _line = Color(0xFFD9C8A7);
const _nearbyRadiusKm = 25.0;
const _tacnaCenter = LatLng(-18.014, -70.253);

class TravelTacApp extends StatelessWidget {
  const TravelTacApp({
    this.catalogRepository,
    this.reviewRepository,
    this.usageStatisticsRepository,
    this.catalogConfigurationError,
    super.key,
  });

  final CatalogRepository? catalogRepository;
  final ReviewRepository? reviewRepository;
  final UsageStatisticsRepository? usageStatisticsRepository;
  final String? catalogConfigurationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TravelTac',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _sandLight,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _clay,
          primary: _clay,
          secondary: _ochre,
          surface: _sandLight,
          onSurface: _charcoal,
        ),
        fontFamily: 'Trebuchet MS',
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            color: _charcoal,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
          headlineMedium: TextStyle(
            color: _charcoal,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
          titleLarge: TextStyle(
            color: _charcoal,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          bodyMedium: TextStyle(color: _muted, height: 1.45),
        ),
      ),
      home: TravelTacHome(
        catalogRepository: catalogRepository,
        reviewRepository: reviewRepository,
        usageStatisticsRepository: usageStatisticsRepository,
        catalogConfigurationError: catalogConfigurationError,
      ),
    );
  }
}
