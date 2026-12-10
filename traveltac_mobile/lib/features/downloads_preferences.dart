part of '../main.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({
    required this.downloadedPois,
    required this.onDownload,
    required this.onPoiTap,
    super.key,
  });

  final List<Poi> downloadedPois;
  final ValueChanged<Poi> onDownload;
  final ValueChanged<Poi> onPoiTap;

  @override
  Widget build(BuildContext context) {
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
                'Prepara información y recursos para consultarlos durante tu visita.',
                style: TextStyle(color: _muted, fontSize: 14),
              ),
              const SizedBox(height: 16),
              const _DemoDataNotice(
                message:
                    'La descarga real de archivos y el almacenamiento local '
                    'se conectarán al gestor de caché y a SQLite.',
              ),
              const SizedBox(height: 20),
              Text(
                'Paquetes en este dispositivo (${downloadedPois.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 11),
              if (downloadedPois.isEmpty)
                const _EmptyState(
                  icon: Icons.cloud_download_outlined,
                  title: 'Aún no hay paquetes offline',
                  message:
                      'Puedes probar el flujo con un punto de interés de muestra.',
                )
              else
                ...downloadedPois.map(
                  (poi) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PoiListTile(poi: poi, onTap: () => onPoiTap(poi)),
                  ),
                ),
              const SizedBox(height: 22),
              Text(
                'Explora puntos de interés',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 11),
              ..._samplePois.map((poi) {
                final isDownloaded = downloadedPois.any(
                  (item) => item.name == poi.name,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DownloadPoiTile(
                    poi: poi,
                    isDownloaded: isDownloaded,
                    onDownload: () => onDownload(poi),
                    onTap: () => onPoiTap(poi),
                  ),
                );
              }),
            ]),
          ),
        ),
      ],
    );
  }
}

class _DownloadPoiTile extends StatelessWidget {
  const _DownloadPoiTile({
    required this.poi,
    required this.isDownloaded,
    required this.onDownload,
    required this.onTap,
  });

  final Poi poi;
  final bool isDownloaded;
  final VoidCallback onDownload;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Expanded(
            child: _PoiListTile(poi: poi, onTap: onTap),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            key: ValueKey('download-${poi.name}'),
            tooltip: isDownloaded ? 'Paquete preparado' : 'Simular descarga',
            onPressed: isDownloaded ? null : onDownload,
            icon: Icon(
              isDownloaded ? Icons.check_rounded : Icons.download_rounded,
            ),
          ),
        ],
      ),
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
