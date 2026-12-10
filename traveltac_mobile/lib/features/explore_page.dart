part of '../main.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    required this.catalogRepository,
    required this.configurationError,
    required this.query,
    required this.category,
    required this.controller,
    required this.onQueryChanged,
    required this.onCategoryChanged,
    required this.onPoiTap,
    super.key,
  });

  final CatalogRepository? catalogRepository;
  final String? configurationError;
  final String query;
  final String category;
  final TextEditingController controller;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<Poi> onPoiTap;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  PublicCatalog? _catalog;
  String? _catalogError;
  bool _isLoadingCatalog = true;
  Position? _currentPosition;
  bool _isLoadingLocation = false;
  bool _nearbyEnabled = false;
  double _radiusKm = 25;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _catalogError = widget.configurationError;
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final repository = widget.catalogRepository;
    if (repository == null) {
      setState(() => _isLoadingCatalog = false);
      return;
    }

    setState(() {
      _isLoadingCatalog = true;
      _catalogError = null;
    });
    try {
      final catalog = await repository.fetchCatalog();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _catalogError = 'No se pudo cargar el catálogo: $error';
      });
    } finally {
      if (mounted) setState(() => _isLoadingCatalog = false);
    }
  }

  Future<void> _enableNearby() async {
    setState(() {
      _isLoadingLocation = true;
      _locationError = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted) return;
      if (!serviceEnabled) {
        setState(() {
          _locationError =
              'Activa los servicios de ubicación para buscar por cercanía.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (!mounted) return;
      }
      if (permission == LocationPermission.denied) {
        setState(() {
          _locationError =
              'Se denegó el permiso de ubicación. Puedes buscar por nombre '
              'o categoría sin compartir tu ubicación.';
        });
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _locationError =
              'El permiso está bloqueado. Actívalo en la configuración del dispositivo.';
        });
        return;
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        setState(() {
          _locationError =
              'No se pudo confirmar el permiso de ubicación del dispositivo.';
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _nearbyEnabled = true;
      });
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
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  void _disableNearby() {
    setState(() {
      _nearbyEnabled = false;
      _currentPosition = null;
      _locationError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = widget.query.trim().toLowerCase();
    final catalog = _catalog;
    final matchingPois = (catalog?.pois ?? const <Poi>[]).where((poi) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
          poi.name.toLowerCase().contains(normalizedQuery) ||
          poi.location.toLowerCase().contains(normalizedQuery);
      final matchesCategory =
          widget.category == 'Todos' || poi.category == widget.category;
      return matchesQuery && matchesCategory;
    }).toList();
    final results = _nearbyEnabled && _currentPosition != null
        ? filterPoisByProximity(
            matchingPois,
            latitude: _currentPosition!.latitude,
            longitude: _currentPosition!.longitude,
            radiusKm: _radiusKm,
          )
        : matchingPois;
    final categories = ['Todos', ...?catalog?.categories];
    final canUseLocation =
        catalog != null && !_isLoadingCatalog && _catalogError == null;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text('DESCUBRE A TU RITMO', style: _eyebrowStyle),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Explorar Tacna',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  IconButton(
                    key: const Key('refresh-catalog'),
                    tooltip: 'Actualizar catálogo',
                    onPressed: _isLoadingCatalog ? null : _loadCatalog,
                    icon: const Icon(Icons.refresh_rounded, color: _clay),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                key: const Key('explore-search'),
                controller: widget.controller,
                onChanged: widget.onQueryChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Busca un punto de interés',
                  prefixIcon: const Icon(Icons.search_rounded, color: _clay),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _line),
                  ),
                ),
              ),
              const SizedBox(height: 13),
              SizedBox(
                height: 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final item = categories[index];
                    return ChoiceChip(
                      label: Text(item),
                      selected: widget.category == item,
                      onSelected: (_) => widget.onCategoryChanged(item),
                      selectedColor: _clay,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: widget.category == item ? _clay : _line,
                      ),
                      labelStyle: TextStyle(
                        color: widget.category == item
                            ? Colors.white
                            : _charcoal,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('nearby-filter'),
                onPressed: _isLoadingLocation || !canUseLocation
                    ? null
                    : _nearbyEnabled
                    ? _disableNearby
                    : _enableNearby,
                icon: _isLoadingLocation
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _nearbyEnabled
                            ? Icons.location_off_outlined
                            : Icons.near_me_outlined,
                      ),
                label: Text(
                  _isLoadingLocation
                      ? 'Obteniendo ubicación…'
                      : _nearbyEnabled
                      ? 'Quitar filtro de cercanía'
                      : 'Buscar cerca de mí',
                ),
              ),
              if (_locationError != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('location-error'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE8DF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_disabled_outlined,
                        color: _clayDark,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _locationError!,
                          style: const TextStyle(
                            color: _clayDark,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_nearbyEnabled) ...[
                const SizedBox(height: 12),
                Text(
                  'Radio de búsqueda: ${_radiusKm.round()} km',
                  style: const TextStyle(
                    color: _charcoal,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Slider(
                  key: const Key('nearby-radius'),
                  value: _radiusKm,
                  min: 5,
                  max: 100,
                  divisions: 19,
                  label: '${_radiusKm.round()} km',
                  activeColor: _clay,
                  onChanged: (value) => setState(() => _radiusKm = value),
                ),
              ],
              const SizedBox(height: 16),
              if (_isLoadingCatalog) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else if (_catalogError != null) ...[
                _CatalogErrorState(
                  message: _catalogError!,
                  onRetry: widget.catalogRepository == null
                      ? null
                      : _loadCatalog,
                ),
              ] else ...[
                Text(
                  '${results.length} ${results.length == 1 ? 'punto de interés' : 'puntos de interés'}',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _nearbyEnabled
                      ? 'Ordenados por distancia desde tu ubicación actual.'
                      : 'El filtro de cercanía solo solicita ubicación al activarlo.',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                if (results.isEmpty)
                  const _EmptyState(
                    icon: Icons.travel_explore_rounded,
                    title: 'No hay puntos de interés para mostrar',
                    message:
                        'Prueba otra búsqueda o categoría. El catálogo se '
                        'actualiza desde Supabase.',
                  )
                else
                  ...results.map(
                    (poi) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: _PoiListTile(
                        poi: poi,
                        onTap: () => widget.onPoiTap(poi),
                        distanceLabel: _nearbyEnabled
                            ? _formatDistance(_distanceTo(poi))
                            : null,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Catálogo público de TravelTac · datos cargados desde Supabase.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  double _distanceTo(Poi poi) => distanceToPoiKm(
    poi,
    latitude: _currentPosition!.latitude,
    longitude: _currentPosition!.longitude,
  );
}
