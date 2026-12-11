part of '../main.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({
    required this.offlinePackageManager,
    required this.configurationError,
    required this.onPoiTap,
    super.key,
  });

  final OfflinePackageManager offlinePackageManager;
  final String? configurationError;
  final ValueChanged<Poi> onPoiTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: offlinePackageManager,
      builder: (context, _) {
        final manager = offlinePackageManager;
        final downloadedPois = manager.offlinePois;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Text('SIN CONEXIÓN', style: _eyebrowStyle),
                  const SizedBox(height: 7),
                  Text(
                    'Contenido offline',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Guarda todos los POI publicados, sus imágenes y audioguías, '
                    'además del mapa de Miculla.',
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: _line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          manager.isDownloading
                              ? 'Descargando paquete…'
                              : manager.hasPackage
                              ? 'Paquete guardado en este dispositivo'
                              : 'Paquete completo de la zona',
                          style: const TextStyle(
                            color: _charcoal,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${manager.completedAssets}/${manager.totalAssets} '
                          'recursos · ${manager.completedTiles}/'
                          '${manager.totalTiles} mosaicos del mapa',
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                        if (manager.isDownloading) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(value: manager.progress),
                        ],
                        if (manager.errorMessage != null) ...[
                          const SizedBox(height: 9),
                          Text(
                            manager.errorMessage!,
                            style: const TextStyle(
                              color: _clayDark,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        if (configurationError != null &&
                            !manager.canDownload) ...[
                          const SizedBox(height: 8),
                          Text(
                            configurationError!,
                            style: const TextStyle(
                              color: _clayDark,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: manager.isDownloading
                              ? OutlinedButton.icon(
                                  onPressed: manager.isCancelling
                                      ? null
                                      : manager.cancelDownload,
                                  icon: const Icon(Icons.close_rounded),
                                  label: Text(
                                    manager.isCancelling
                                        ? 'Cancelando…'
                                        : 'Cancelar descarga',
                                  ),
                                )
                              : FilledButton.icon(
                                  onPressed: manager.canDownload
                                      ? manager.downloadPackage
                                      : null,
                                  icon: Icon(
                                    manager.hasPackage
                                        ? Icons.refresh_rounded
                                        : Icons.download_rounded,
                                  ),
                                  label: Text(
                                    manager.hasPackage
                                        ? 'Actualizar paquete'
                                        : 'Descargar para usar sin conexión',
                                  ),
                                ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Mapa vectorial de OpenFreeMap/OpenMapTiles con datos '
                          'de OpenStreetMap. Área de 3 km y zoom 10–14; hasta '
                          '3.000 mosaicos o 50 MB por descarga.',
                          style: TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Puntos disponibles sin conexión (${downloadedPois.length})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 11),
                  if (downloadedPois.isEmpty)
                    const _EmptyState(
                      icon: Icons.cloud_download_outlined,
                      title: 'Aún no hay paquetes offline',
                      message:
                          'Descarga el paquete con conexión para consultar '
                          'los puntos y recursos durante tu visita.',
                    )
                  else
                    ...downloadedPois.map(
                      (poi) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _PoiListTile(
                          poi: poi,
                          onTap: () => onPoiTap(poi),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  bool _proximityEnabled = false;
  double _geofenceRadius = 100;
  double _playbackSpeed = 1;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
      children: [
        Text('PERSONALIZA TU VISITA', style: _eyebrowStyle),
        const SizedBox(height: 7),
        Text('Ajustes', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        const Text(
          'Preferencias de accesibilidad, audio y proximidad.',
          style: TextStyle(color: _muted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        _SettingsSection(
          title: 'Proximidad',
          icon: Icons.radar_rounded,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Avisar cerca de un puntos de interés'),
              subtitle: const Text(
                'La detección GPS y las notificaciones aún no están conectadas.',
              ),
              value: _proximityEnabled,
              activeThumbColor: _clay,
              onChanged: (value) => setState(() => _proximityEnabled = value),
            ),
            Text('Radio de aviso: ${_geofenceRadius.round()} m'),
            Slider(
              value: _geofenceRadius,
              min: 50,
              max: 500,
              divisions: 9,
              activeColor: _clay,
              onChanged: _proximityEnabled
                  ? (value) => setState(() => _geofenceRadius = value)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 13),
        _SettingsSection(
          title: 'Audioguía',
          icon: Icons.headphones_rounded,
          children: [
            const Text(
              'Ajuste de velocidad para cuando el reproductor esté disponible.',
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<double>(
              initialValue: _playbackSpeed,
              decoration: const InputDecoration(
                labelText: 'Velocidad de reproducción',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 0.75, child: Text('0.75×')),
                DropdownMenuItem(value: 1, child: Text('1.0×')),
                DropdownMenuItem(value: 1.25, child: Text('1.25×')),
                DropdownMenuItem(value: 1.5, child: Text('1.5×')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _playbackSpeed = value);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _DemoDataNotice(
          message:
              'Estos ajustes son temporales en esta demostración y todavía '
              'no se guardan al cerrar la app.',
        ),
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _clay),
                const SizedBox(width: 9),
                Text(
                  title,
                  style: const TextStyle(
                    color: _charcoal,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ...children,
          ],
        ),
      ),
    );
  }
}
