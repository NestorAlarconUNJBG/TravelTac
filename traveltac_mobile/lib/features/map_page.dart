part of '../main.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    required this.catalogRepository,
    required this.offlinePackageManager,
    required this.isActive,
    required this.onPoiTap,
    super.key,
  });

  final CatalogRepository? catalogRepository;
  final OfflinePackageManager offlinePackageManager;
  final bool isActive;
  final ValueChanged<Poi> onPoiTap;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const _simulateLocation = bool.fromEnvironment('SIMULATE_LOCATION');
  static const _simulatedLatitude = -17.8753113;
  static const _simulatedLongitude = -70.1041246;
  static const _simulatedZoom = 17.5;

  final _mapController = MapController();
  final _geofenceTracker = PoiGeofenceTracker();
  final _notifications = FlutterLocalNotificationsPlugin();
  List<Poi> _pois = const [];
  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;
  String? _catalogError;
  String? _locationError;
  bool _isLoadingCatalog = true;
  bool _isLoadingLocation = false;
  bool _mapReady = false;
  bool _followLocation = true;
  bool _notificationsInitialized = false;
  Future<void>? _notificationsInitialization;
  bool _notificationsAllowed = true;
  String? _notificationError;
  String? _pendingNotificationPoiId;
  String? _offlineMapTileRoot;
  vector_renderer.Theme? _offlineMapTheme;
  String? _offlineMapStyleError;

  @override
  void initState() {
    super.initState();
    widget.offlinePackageManager.addListener(_onOfflinePackageChanged);
    unawaited(_loadOfflineMapAssets());
    _loadPois();
    if (Platform.isAndroid || Platform.isIOS) {
      unawaited(_initializeNotifications());
    }
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.offlinePackageManager != widget.offlinePackageManager) {
      oldWidget.offlinePackageManager.removeListener(_onOfflinePackageChanged);
      widget.offlinePackageManager.addListener(_onOfflinePackageChanged);
      unawaited(_loadOfflineMapAssets());
    }
    if (widget.isActive && !oldWidget.isActive) {
      _startLocationTracking();
    } else if (!widget.isActive && oldWidget.isActive) {
      _positionSubscription?.cancel();
      _positionSubscription = null;
      _mapReady = false;
    }
  }

  @override
  void dispose() {
    widget.offlinePackageManager.removeListener(_onOfflinePackageChanged);
    _positionSubscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _onOfflinePackageChanged() {
    if (!mounted) return;
    if (widget.catalogRepository == null &&
        widget.offlinePackageManager.hasPackage) {
      setState(() {
        _pois = widget.offlinePackageManager.offlinePois;
        _isLoadingCatalog = false;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _loadOfflineMapAssets() async {
    try {
      final tileRoot = await widget.offlinePackageManager.micullaTileRoot;
      final styleJson = jsonDecode(
        await rootBundle.loadString('assets/miculla_map_style.json'),
      );
      if (styleJson is! Map<String, dynamic>) {
        throw const FormatException('El estilo offline del mapa no es válido.');
      }
      final theme = vector_renderer.ThemeReader().read(styleJson);
      if (!mounted) return;
      setState(() {
        _offlineMapTileRoot = tileRoot;
        _offlineMapTheme = theme;
        _offlineMapStyleError = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _offlineMapStyleError = 'No se pudo preparar el mapa offline: $error';
      });
    }
  }

  Future<void> _loadPois() async {
    final repository = widget.catalogRepository;
    if (repository == null) {
      setState(() {
        _pois = widget.offlinePackageManager.hasPackage
            ? widget.offlinePackageManager.offlinePois
            : _samplePois;
        _isLoadingCatalog = false;
      });
      _openPendingNotificationPoi();
      _checkPoiGeofences(_currentPosition);
      return;
    }

    try {
      final catalog = await repository.fetchCatalog();
      if (!mounted) return;
      setState(() {
        _pois = catalog.pois;
        _catalogError = null;
      });
      _openPendingNotificationPoi();
      _checkPoiGeofences(_currentPosition);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _pois = widget.offlinePackageManager.offlinePois;
        _catalogError = _pois.isEmpty
            ? 'No se pudieron cargar los puntos: $error'
            : 'Sin conexión. Se muestran los puntos descargados.';
      });
    } finally {
      if (mounted) setState(() => _isLoadingCatalog = false);
    }
  }

  Future<void> _startLocationTracking() async {
    if (_isLoadingLocation || _positionSubscription != null) return;
    setState(() {
      _isLoadingLocation = true;
      _locationError = null;
    });

    try {
      if (_simulateLocation) {
        final position = Position(
          latitude: _simulatedLatitude,
          longitude: _simulatedLongitude,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
          isMocked: true,
        );
        if (!mounted) return;
        setState(() {
          _currentPosition = position;
          _isLoadingLocation = false;
        });
        if (!_shouldKeepMicullaMapCentered(position)) {
          _moveToPosition(position, zoom: _simulatedZoom);
        }
        await _initializeNotifications();
        await _requestNotificationPermission();
        _checkPoiGeofences(position);
        return;
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _LocationUnavailable(
          'Activa los servicios de ubicación para mostrar tu posición.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const _LocationUnavailable(
          'Se denegó el permiso de ubicación. Puedes activarlo desde el botón '
          'de ubicación cuando quieras.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        throw const _LocationUnavailable(
          'El permiso de ubicación está bloqueado. Actívalo en la configuración '
          'del dispositivo.',
        );
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw const _LocationUnavailable(
          'No se pudo confirmar el permiso de ubicación del dispositivo.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _isLoadingLocation = false;
      });
      if (!_shouldKeepMicullaMapCentered(position)) _moveToPosition(position);
      await _initializeNotifications();
      await _requestNotificationPermission();
      _checkPoiGeofences(position);
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            (position) {
              if (!mounted) return;
              setState(() {
                _currentPosition = position;
                _locationError = null;
              });
              if (!_shouldKeepMicullaMapCentered(position)) {
                _moveToPosition(position);
              }
              _checkPoiGeofences(position);
            },
            onError: (Object error) {
              if (!mounted) return;
              setState(() {
                _locationError = 'Se interrumpió el seguimiento GPS: $error';
                _positionSubscription = null;
              });
            },
          );
    } on _LocationUnavailable catch (error) {
      if (!mounted) return;
      setState(() => _locationError = error.message);
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _locationError =
            'No se obtuvo la ubicación a tiempo. Comprueba la señal GPS e inténtalo nuevamente.';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError =
            'No se pudo obtener la ubicación: ${error.message ?? error.code}';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _locationError =
            'La ubicación no está disponible en esta plataforma o entorno.';
      });
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  Future<void> _initializeNotifications() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (_notificationsInitialized) return;
    _notificationsInitialization ??= _initializeNotificationPlugin();
    await _notificationsInitialization;
  }

  Future<void> _initializeNotificationPlugin() async {
    try {
      await _notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      final androidNotifications = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidNotifications?.createNotificationChannel(
        const AndroidNotificationChannel(
          'poi_geofence',
          'Puntos de interés cercanos',
          description: 'Avisos al llegar a un punto de interés.',
          importance: Importance.high,
        ),
      );
      _notificationsInitialized = true;
      final launchDetails = await _notifications
          .getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchPayload != null) {
        _openPoiFromNotification(launchPayload);
      }
    } on PlatformException catch (error) {
      _setNotificationError(
        'No se pudo preparar la navegación desde notificaciones: '
        '${error.message ?? error.code}',
      );
    } on MissingPluginException {
      _setNotificationError(
        'Las notificaciones no están disponibles en esta plataforma.',
      );
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;

    try {
      final androidPermission = await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      final iosPermission = await _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _notificationsAllowed = androidPermission ?? iosPermission ?? true;
      if (!_notificationsAllowed && mounted) {
        setState(() {
          _notificationError =
              'Activa los permisos de notificaciones para recibir avisos '
              'cuando estés cerca de un punto de interés.';
        });
      } else if (mounted) {
        setState(() => _notificationError = null);
      }
    } on PlatformException catch (error) {
      _notificationsAllowed = false;
      _setNotificationError(
        'No se pudieron habilitar las notificaciones: '
        '${error.message ?? error.code}',
      );
    } on MissingPluginException {
      _notificationsAllowed = false;
      _setNotificationError(
        'Las notificaciones no están disponibles en esta plataforma.',
      );
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final poiId = response.payload;
    if (poiId != null) _openPoiFromNotification(poiId);
  }

  void _openPoiFromNotification(String poiId) {
    Poi? poi;
    for (final item in _pois) {
      if (item.id == poiId) {
        poi = item;
        break;
      }
    }
    if (poi == null) {
      _pendingNotificationPoiId = poiId;
      return;
    }
    _pendingNotificationPoiId = null;
    widget.onPoiTap(poi);
  }

  void _openPendingNotificationPoi() {
    final poiId = _pendingNotificationPoiId;
    if (poiId != null) _openPoiFromNotification(poiId);
  }

  void _checkPoiGeofences(Position? position) {
    if (position == null) return;

    final enteredPois = _geofenceTracker.update(
      pois: _pois,
      latitude: position.latitude,
      longitude: position.longitude,
    );
    for (final poi in enteredPois) {
      unawaited(_showPoiNotification(poi));
    }
  }

  Future<void> _showPoiNotification(Poi poi) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (!_notificationsAllowed) return;

    try {
      await _notifications.show(
        _notificationIdForPoi(poi.id),
        'Estás cerca de ${poi.name}',
        'Has llegado a su zona de interés. Toca para descubrir su historia.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'poi_geofence',
            'Puntos de interés cercanos',
            channelDescription: 'Avisos al llegar a un punto de interés.',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: poi.id,
      );
    } on PlatformException catch (error) {
      _setNotificationError(
        'No se pudo mostrar el aviso de ${poi.name}: '
        '${error.message ?? error.code}',
      );
    } on MissingPluginException {
      _setNotificationError(
        'Las notificaciones no están disponibles en esta plataforma.',
      );
    }
  }

  void _setNotificationError(String message) {
    if (!mounted) return;
    setState(() => _notificationError = message);
  }

  int _notificationIdForPoi(String poiId) {
    return poiId.codeUnits.fold<int>(
      0,
      (hash, character) => (hash * 31 + character) & 0x7fffffff,
    );
  }

  void _moveToPosition(Position position, {double? zoom}) {
    if (_mapReady && _followLocation) {
      _mapController.move(
        LatLng(position.latitude, position.longitude),
        zoom ?? _mapController.camera.zoom,
      );
    }
  }

  bool _shouldKeepMicullaMapCentered(Position position) {
    if (!widget.offlinePackageManager.hasMicullaMap) return false;
    for (final poi in widget.offlinePackageManager.offlinePois) {
      if (poi.name.toLowerCase().contains('miculla')) {
        return distanceToPoiKm(
              poi,
              latitude: position.latitude,
              longitude: position.longitude,
            ) >
            3;
      }
    }
    return false;
  }

  void _onMapReady() {
    _mapReady = true;
    final position = _currentPosition;
    if (position != null && !_shouldKeepMicullaMapCentered(position)) {
      _moveToPosition(
        position,
        zoom: _simulateLocation ? _simulatedZoom : null,
      );
    }
  }

  List<Poi> get _visiblePois {
    final position = _currentPosition;
    if (position == null) return _pois;
    return filterPoisByProximity(
      _pois,
      latitude: position.latitude,
      longitude: position.longitude,
      radiusKm: _nearbyRadiusKm,
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = _currentPosition;
    final visiblePois = _visiblePois;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text('ORIENTACIÓN', style: _eyebrowStyle),
              const SizedBox(height: 7),
              Text(
                'Mapa de Tacna',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 7),
              const Text(
                'Explora los puntos de interés y abre sus fichas desde el mapa.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const SizedBox(height: 17),
              _InteractiveMap(
                controller: _mapController,
                pois: visiblePois,
                position: position,
                offlinePackageManager: widget.offlinePackageManager,
                offlineMapTileRoot: _offlineMapTileRoot,
                offlineMapTheme: _offlineMapTheme,
                enabled: widget.isActive,
                onMapReady: _onMapReady,
                onPositionChanged: (hasGesture) {
                  if (hasGesture) _followLocation = false;
                },
                onPoiTap: widget.onPoiTap,
              ),
              const SizedBox(height: 11),
              if (_locationError != null)
                _MapMessage(
                  icon: Icons.location_off_rounded,
                  message: _locationError!,
                  actionLabel: 'Reintentar',
                  onAction: _startLocationTracking,
                )
              else
                _MapMessage(
                  icon: position == null
                      ? Icons.my_location_rounded
                      : Icons.gps_fixed_rounded,
                  message: position == null
                      ? 'Activa tu ubicación para ver tu posición en tiempo real '
                            'y descubrir puntos en un radio de 25 km.'
                      : _simulateLocation
                      ? 'Ubicación simulada · ${position.latitude.toStringAsFixed(7)}, '
                            '${position.longitude.toStringAsFixed(7)} · ${visiblePois.length} '
                            'puntos en un radio de 25 km.'
                      : 'Ubicación en tiempo real · ${visiblePois.length} '
                            'puntos en un radio de 25 km.',
                  actionLabel: _isLoadingLocation
                      ? 'Localizando…'
                      : position == null
                      ? 'Activar ubicación'
                      : 'Centrar',
                  onAction: _isLoadingLocation
                      ? null
                      : position == null
                      ? _startLocationTracking
                      : () {
                          _followLocation = true;
                          _moveToPosition(position);
                        },
                ),
              if (_notificationError != null) ...[
                const SizedBox(height: 8),
                _MapMessage(
                  icon: Icons.notifications_off_outlined,
                  message: _notificationError!,
                  actionLabel: '',
                  onAction: null,
                ),
              ],
              if (_isLoadingCatalog) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (_catalogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _catalogError!,
                  style: const TextStyle(color: _clayDark, fontSize: 12),
                ),
              ],
              if (_offlineMapStyleError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _offlineMapStyleError!,
                  style: const TextStyle(color: _clayDark, fontSize: 12),
                ),
              ],
              const SizedBox(height: 21),
              Text(
                position == null ? 'Puntos de interés' : 'Puntos cercanos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 11),
              if (visiblePois.isEmpty && !_isLoadingCatalog)
                const _EmptyState(
                  icon: Icons.place_outlined,
                  title: 'No hay puntos de interés cercanos',
                  message:
                      'No encontramos atractivos publicados dentro de 25 km '
                      'de tu ubicación.',
                )
              else
                ...visiblePois.map(
                  (poi) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PoiListTile(
                      poi: poi,
                      onTap: () => widget.onPoiTap(poi),
                      distanceLabel: position == null
                          ? null
                          : '${distanceToPoiKm(poi, latitude: position.latitude, longitude: position.longitude).toStringAsFixed(1)} km',
                    ),
                  ),
                ),
              if (widget.catalogRepository == null) const _DemoDataNotice(),
            ]),
          ),
        ),
      ],
    );
  }
}

class _LocationUnavailable implements Exception {
  const _LocationUnavailable(this.message);

  final String message;
}

class _InteractiveMap extends StatelessWidget {
  const _InteractiveMap({
    required this.controller,
    required this.pois,
    required this.position,
    required this.offlinePackageManager,
    required this.offlineMapTileRoot,
    required this.offlineMapTheme,
    required this.enabled,
    required this.onMapReady,
    required this.onPositionChanged,
    required this.onPoiTap,
  });

  final MapController controller;
  final List<Poi> pois;
  final Position? position;
  final OfflinePackageManager offlinePackageManager;
  final String? offlineMapTileRoot;
  final vector_renderer.Theme? offlineMapTheme;
  final bool enabled;
  final VoidCallback onMapReady;
  final ValueChanged<bool> onPositionChanged;
  final ValueChanged<Poi> onPoiTap;

  @override
  Widget build(BuildContext context) {
    Poi? micullaPoi;
    for (final poi in offlinePackageManager.offlinePois) {
      if (poi.name.toLowerCase().contains('miculla')) {
        micullaPoi = poi;
        break;
      }
    }
    final showOfflineMap =
        offlinePackageManager.hasMicullaMap &&
        offlineMapTileRoot != null &&
        offlineMapTheme != null;
    return Container(
      height: 360,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFE7DFC9),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
      ),
      child: enabled
          ? Stack(
              children: [
                FlutterMap(
                  mapController: controller,
                  options: MapOptions(
                    initialCenter: showOfflineMap && micullaPoi != null
                        ? LatLng(micullaPoi.latitude, micullaPoi.longitude)
                        : _tacnaCenter,
                    initialZoom: showOfflineMap ? 14 : 10.5,
                    minZoom: showOfflineMap ? 10 : 4,
                    maxZoom: 18,
                    onMapReady: onMapReady,
                    onPositionChanged: (_, hasGesture) =>
                        onPositionChanged(hasGesture),
                  ),
                  children: [
                    if (showOfflineMap)
                      VectorTileLayer(
                        tileProviders: TileProviders({
                          'openmaptiles': OfflineFileVectorTileProvider(
                            root: offlineMapTileRoot!,
                          ),
                        }),
                        theme: offlineMapTheme!,
                        layerMode: VectorTileLayerMode.vector,
                      )
                    else
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.traveltac_mobile',
                      ),
                    MarkerLayer(
                      markers: [
                        ...pois.map(
                          (poi) => Marker(
                            point: LatLng(poi.latitude, poi.longitude),
                            width: 140,
                            height: 66,
                            alignment: Alignment.topCenter,
                            child: _PoiMapMarker(
                              poi: poi,
                              onTap: () => onPoiTap(poi),
                            ),
                          ),
                        ),
                        if (position != null)
                          Marker(
                            point: LatLng(
                              position!.latitude,
                              position!.longitude,
                            ),
                            width: 42,
                            height: 42,
                            child: const _CurrentLocationMarker(),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 8,
                  bottom: 7,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(5),
                    child: InkWell(
                      onTap: showOfflineMap
                          ? _openOpenFreeMapAttribution
                          : _openOpenStreetMapCopyright,
                      borderRadius: BorderRadius.circular(5),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        child: Text(
                          showOfflineMap
                              ? '© OpenStreetMap · OpenMapTiles · OpenFreeMap'
                              : '© OpenStreetMap contributors',
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : const ColoredBox(
              color: Color(0xFFE7DFC9),
              child: Center(
                child: Icon(Icons.map_outlined, color: _clayDark, size: 42),
              ),
            ),
    );
  }
}

Future<void> _openOpenStreetMapCopyright() async {
  await launchUrl(
    Uri.parse('https://www.openstreetmap.org/copyright'),
    mode: LaunchMode.externalApplication,
  );
}

Future<void> _openOpenFreeMapAttribution() async {
  await launchUrl(
    Uri.parse('https://openfreemap.org/'),
    mode: LaunchMode.externalApplication,
  );
}

class _PoiMapMarker extends StatelessWidget {
  const _PoiMapMarker({required this.poi, required this.onTap});

  final Poi poi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: poi.name,
      child: GestureDetector(
        key: ValueKey('map-pin-${poi.name}'),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: poi.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.place_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
            Container(
              constraints: const BoxConstraints(maxWidth: 130),
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                poi.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _charcoal,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrentLocationMarker extends StatelessWidget {
  const _CurrentLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0x332196F3),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Center(
        child: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: Colors.blue.shade700,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
        ),
      ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _sand,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: _clayDark, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: _clayDark,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
          if (onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel))
          else
            Text(actionLabel, style: const TextStyle(color: _muted)),
        ],
      ),
    );
  }
}
