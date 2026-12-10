part of '../main.dart';

class PoiDetailPage extends StatefulWidget {
  const PoiDetailPage({
    required this.poi,
    required this.isDownloaded,
    required this.onDownload,
    super.key,
  });

  final Poi poi;
  final bool isDownloaded;
  final VoidCallback onDownload;

  @override
  State<PoiDetailPage> createState() => _PoiDetailPageState();
}

class _PoiDetailPageState extends State<PoiDetailPage> {
  late bool _isDownloaded;
  final _reviewController = TextEditingController();
  final List<String> _demoReviews = [];
  int _rating = 5;

  @override
  void initState() {
    super.initState();
    _isDownloaded = widget.isDownloaded;
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  void _submitReview() {
    final comment = _reviewController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe un comentario antes de enviarlo.'),
        ),
      );
      return;
    }
    setState(() {
      _demoReviews.insert(0, '$_rating/5 · $comment');
      _reviewController.clear();
      _rating = 5;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Reseña añadida solo a esta vista de demostración.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final poi = widget.poi;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _sandLight,
        title: const Text('Punto de interés'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        children: [
          Container(
            height: 210,
            decoration: BoxDecoration(
              color: poi.color,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              poi.icon,
              size: 92,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 20),
          Text(poi.category.toUpperCase(), style: _eyebrowStyle),
          const SizedBox(height: 7),
          Text(poi.name, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 11),
          Row(
            children: [
              const Icon(Icons.place_outlined, size: 18, color: _clay),
              const SizedBox(width: 5),
              Expanded(child: Text(poi.location)),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Sobre este lugar',
            style: TextStyle(
              color: _charcoal,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            poi.description,
            style: const TextStyle(color: _muted, fontSize: 15, height: 1.6),
          ),
          const SizedBox(height: 22),
          _SettingsSection(
            title: 'Audioguía',
            icon: Icons.headphones_rounded,
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: null,
                    tooltip: 'Reproductor pendiente de integración',
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'No hay un archivo de audio conectado para este punto de interés.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const Row(
                children: [
                  Text('0:00', style: TextStyle(color: _muted, fontSize: 11)),
                  Expanded(child: Slider(value: 0, onChanged: null)),
                  Text('0:00', style: TextStyle(color: _muted, fontSize: 11)),
                ],
              ),
              const _DemoDataNotice(
                message:
                    'La reproducción en segundo plano requiere integrar el '
                    'reproductor y los archivos publicados.',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SettingsSection(
            title: 'Contenido sin conexión',
            icon: Icons.download_rounded,
            children: [
              const Text(
                'Paquete del punto de interés: texto, imágenes y audioguía.',
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isDownloaded
                      ? null
                      : () {
                          widget.onDownload();
                          setState(() => _isDownloaded = true);
                        },
                  icon: Icon(
                    _isDownloaded
                        ? Icons.check_circle_outline_rounded
                        : Icons.download_rounded,
                  ),
                  label: Text(
                    _isDownloaded
                        ? 'Paquete marcado en esta demostración'
                        : 'Simular descarga del paquete',
                  ),
                ),
              ),
              const _DemoDataNotice(
                message:
                    'No se descargan archivos todavía; esta selección solo '
                    'se conserva mientras la app está abierta.',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ReviewForm(
            controller: _reviewController,
            rating: _rating,
            reviews: _demoReviews,
            onRatingChanged: (rating) => setState(() => _rating = rating),
            onSubmit: _submitReview,
          ),
          const SizedBox(height: 18),
          const Text(
            'Información de muestra. El catálogo y las reseñas se conectarán '
            'a Supabase posteriormente.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ReviewForm extends StatelessWidget {
  const _ReviewForm({
    required this.controller,
    required this.rating,
    required this.reviews,
    required this.onRatingChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final int rating;
  final List<String> reviews;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'Reseñas',
      icon: Icons.rate_review_outlined,
      children: [
        const Text(
          '¿Cómo fue tu visita?',
          style: TextStyle(color: _charcoal, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 5),
        Row(
          children: List.generate(
            5,
            (index) => IconButton(
              tooltip: 'Calificar ${index + 1} de 5',
              visualDensity: VisualDensity.compact,
              onPressed: () => onRatingChanged(index + 1),
              icon: Icon(
                index < rating
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: _ochre,
              ),
            ),
          ),
        ),
        TextField(
          key: const Key('review-comment'),
          controller: controller,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'Comparte tu experiencia',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onSubmit,
            icon: const Icon(Icons.send_rounded),
            label: const Text('Enviar reseña de prueba'),
          ),
        ),
        const SizedBox(height: 6),
        const _DemoDataNotice(
          message:
              'Las reseñas no se publican ni se envían a un servidor en esta '
              'demostración.',
        ),
        if (reviews.isNotEmpty) ...[
          const SizedBox(height: 13),
          const Divider(),
          for (final review in reviews)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: _sand,
                child: Icon(Icons.person_outline, color: _clayDark),
              ),
              title: Text(review),
              subtitle: const Text('Vista previa local'),
            ),
        ],
      ],
    );
  }
}
