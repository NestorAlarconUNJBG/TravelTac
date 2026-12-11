part of '../main.dart';

enum _AudioGuideStatus { notDownloaded, downloading, loading, ready, error }

class PoiDetailPage extends StatefulWidget {
  const PoiDetailPage({
    required this.poi,
    required this.isDownloaded,
    required this.onDownload,
    this.reviewRepository,
    this.usageStatisticsRepository,
    super.key,
  });

  final Poi poi;
  final bool isDownloaded;
  final VoidCallback onDownload;
  final ReviewRepository? reviewRepository;
  final UsageStatisticsRepository? usageStatisticsRepository;

  @override
  State<PoiDetailPage> createState() => _PoiDetailPageState();
}

class _PoiDetailPageState extends State<PoiDetailPage> {
  late bool _isDownloaded;
  final _reviewNameController = TextEditingController();
  final _reviewController = TextEditingController();
  List<PoiReview> _reviews = const [];
  bool _isLoadingReviews = false;
  bool _isSubmittingReview = false;
  String? _reviewsError;
  final _audioPlayer = AudioPlayer();
  final _offlineAssetStore = OfflineAssetStore();
  final _audioHttpClient = HttpClient();
  StreamSubscription<PlayerState>? _audioStateSubscription;
  StreamSubscription<Duration>? _audioPositionSubscription;
  StreamSubscription<Duration>? _audioDurationSubscription;
  PlayerState _audioState = PlayerState.stopped;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  File? _cachedAudioFile;
  _AudioGuideStatus _audioGuideStatus = _AudioGuideStatus.notDownloaded;
  String? _audioError;
  int _audioBytesDownloaded = 0;
  int? _audioTotalBytes;
  bool _isPreparingAudio = false;
  int _rating = 5;

  @override
  void initState() {
    super.initState();
    _isDownloaded = widget.isDownloaded;
    if (widget.reviewRepository != null) unawaited(_loadReviews());
    if (widget.usageStatisticsRepository != null) {
      unawaited(_recordPoiView());
    }
    unawaited(_loadCachedAudio());
    _audioStateSubscription = _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _audioState = state;
        if (state == PlayerState.playing ||
            state == PlayerState.paused ||
            state == PlayerState.completed) {
          _audioGuideStatus = _AudioGuideStatus.ready;
        }
      });
    });
    _audioPositionSubscription = _audioPlayer.onPositionChanged.listen((
      position,
    ) {
      if (mounted) setState(() => _audioPosition = position);
    });
    _audioDurationSubscription = _audioPlayer.onDurationChanged.listen((
      duration,
    ) {
      if (mounted) setState(() => _audioDuration = duration);
    });
  }

  @override
  void dispose() {
    _reviewNameController.dispose();
    _reviewController.dispose();
    unawaited(_audioStateSubscription?.cancel());
    unawaited(_audioPositionSubscription?.cancel());
    unawaited(_audioDurationSubscription?.cancel());
    unawaited(_audioPlayer.dispose());
    _audioHttpClient.close(force: true);
    super.dispose();
  }

  Future<void> _loadCachedAudio() async {
    final audioUrl = widget.poi.audioUrl;
    if (audioUrl == null) return;

    try {
      final cachedFile = await _offlineAssetStore.findCachedAsset(
        audioUrl,
        poiId: widget.poi.id,
      );
      if (!mounted || cachedFile == null) return;
      setState(() {
        _cachedAudioFile = cachedFile;
        _audioGuideStatus = _AudioGuideStatus.ready;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _audioGuideStatus = _AudioGuideStatus.error;
        _audioError = 'No se pudo comprobar el audio guardado: $error';
      });
    }
  }

  Future<void> _toggleAudio() async {
    final audioUrl = widget.poi.audioUrl;
    if (audioUrl == null || _isPreparingAudio) return;

    try {
      if (_audioState == PlayerState.playing) {
        await _audioPlayer.pause();
      } else if (_audioState == PlayerState.paused) {
        await _audioPlayer.resume();
      } else {
        setState(() {
          _isPreparingAudio = true;
          _audioError = null;
        });
        var audioFile = _cachedAudioFile;
        if (audioFile == null || !await audioFile.exists()) {
          setState(() {
            _audioGuideStatus = _AudioGuideStatus.downloading;
            _audioBytesDownloaded = 0;
            _audioTotalBytes = null;
          });
          audioFile = await _offlineAssetStore.download(
            audioUrl,
            poiId: widget.poi.id,
            client: _audioHttpClient,
            onProgress: (downloaded, total) {
              if (!mounted) return;
              setState(() {
                _audioBytesDownloaded = downloaded;
                _audioTotalBytes = total;
              });
            },
          );
          _cachedAudioFile = audioFile;
        }
        if (!mounted) return;
        setState(() => _audioGuideStatus = _AudioGuideStatus.loading);
        await _audioPlayer.play(DeviceFileSource(audioFile.path));
        final statisticsRepository = widget.usageStatisticsRepository;
        final multimediaId = widget.poi.audioMultimediaId;
        if (statisticsRepository != null && multimediaId != null) {
          unawaited(_recordAudioPlayback(multimediaId));
        }
      }
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _audioGuideStatus = _AudioGuideStatus.error;
        _audioError = 'No se pudo preparar la audioguía: $error';
      });
    } finally {
      _isPreparingAudio = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _recordPoiView() async {
    final repository = widget.usageStatisticsRepository;
    if (repository == null) return;
    try {
      await repository.recordPoiView(widget.poi.id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo registrar la visita: $error')),
      );
    }
  }

  Future<void> _recordAudioPlayback(String multimediaId) async {
    final repository = widget.usageStatisticsRepository;
    if (repository == null) return;
    try {
      await repository.recordAudioPlayback(multimediaId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo registrar la reproducción: $error')),
      );
    }
  }

  String get _audioStatusMessage {
    switch (_audioGuideStatus) {
      case _AudioGuideStatus.notDownloaded:
        return 'Se descargará de internet al reproducirla.';
      case _AudioGuideStatus.downloading:
        final totalBytes = _audioTotalBytes;
        if (totalBytes == null || totalBytes <= 0) {
          return 'Descargando de internet… '
              '${_formatAudioBytes(_audioBytesDownloaded)}';
        }
        final percent = (_audioBytesDownloaded * 100 / totalBytes)
            .clamp(0, 100)
            .round();
        return 'Descargando de internet… $percent%';
      case _AudioGuideStatus.loading:
        return 'Descarga completa · cargando audio…';
      case _AudioGuideStatus.ready:
        return 'Audio descargado y guardado en este dispositivo.';
      case _AudioGuideStatus.error:
        return _audioError ?? 'No se pudo preparar el audio.';
    }
  }

  String _formatAudioBytes(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatAudioTime(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _loadReviews() async {
    final repository = widget.reviewRepository;
    if (repository == null) return;

    setState(() {
      _isLoadingReviews = true;
      _reviewsError = null;
    });
    try {
      final reviews = await repository.fetchApprovedReviews(widget.poi.id);
      if (!mounted) return;
      setState(() => _reviews = reviews);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _reviewsError = 'No se pudieron cargar las reseñas: $error',
      );
    } finally {
      if (mounted) setState(() => _isLoadingReviews = false);
    }
  }

  Future<void> _submitReview() async {
    final authorName = _reviewNameController.text.trim();
    final comment = _reviewController.text.trim();
    if (authorName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe tu nombre antes de enviarlo.')),
      );
      return;
    }
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe un comentario antes de enviarlo.'),
        ),
      );
      return;
    }
    final repository = widget.reviewRepository;
    if (repository == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conéctate a Supabase para enviar una reseña.'),
        ),
      );
      return;
    }

    setState(() => _isSubmittingReview = true);
    try {
      await repository.submitReview(
        poiId: widget.poi.id,
        authorName: authorName,
        rating: _rating,
        comment: comment,
      );
      if (!mounted) return;
      _reviewNameController.clear();
      _reviewController.clear();
      setState(() => _rating = 5);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reseña enviada. Aparecerá cuando sea aprobada.'),
        ),
      );
      await _loadReviews();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo enviar la reseña: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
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
          _PoiCoverImage(poi: poi),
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
          if (poi.story != null) ...[
            const SizedBox(height: 20),
            const Text(
              'Historia',
              style: TextStyle(
                color: _charcoal,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              poi.story!,
              style: const TextStyle(color: _muted, fontSize: 15, height: 1.6),
            ),
          ],
          const SizedBox(height: 22),
          _SettingsSection(
            title: 'Audioguía',
            icon: Icons.headphones_rounded,
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: poi.audioUrl == null || _isPreparingAudio
                        ? null
                        : _toggleAudio,
                    tooltip: _audioState == PlayerState.playing
                        ? 'Pausar audioguía'
                        : 'Reproducir audioguía',
                    icon: Icon(
                      _audioState == PlayerState.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          poi.audioUrl == null
                              ? 'No hay audioguía publicada para este punto de interés.'
                              : 'Audioguía principal',
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                        if (poi.audioUrl != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (_audioGuideStatus ==
                                      _AudioGuideStatus.downloading ||
                                  _audioGuideStatus ==
                                      _AudioGuideStatus.loading)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else
                                Icon(
                                  _audioGuideStatus == _AudioGuideStatus.ready
                                      ? Icons.offline_pin_outlined
                                      : _audioGuideStatus ==
                                            _AudioGuideStatus.error
                                      ? Icons.error_outline
                                      : Icons.cloud_download_outlined,
                                  size: 15,
                                  color:
                                      _audioGuideStatus ==
                                          _AudioGuideStatus.error
                                      ? _clay
                                      : _muted,
                                ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  _audioStatusMessage,
                                  style: TextStyle(
                                    color:
                                        _audioGuideStatus ==
                                            _AudioGuideStatus.error
                                        ? _clayDark
                                        : _muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    _formatAudioTime(_audioPosition),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                  Expanded(
                    child: Slider(
                      value: _audioDuration.inMilliseconds == 0
                          ? 0
                          : _audioPosition.inMilliseconds
                                .clamp(0, _audioDuration.inMilliseconds)
                                .toDouble(),
                      max: _audioDuration.inMilliseconds == 0
                          ? 1
                          : _audioDuration.inMilliseconds.toDouble(),
                      onChanged:
                          poi.audioUrl == null ||
                              _isPreparingAudio ||
                              _audioDuration == Duration.zero
                          ? null
                          : (value) => _audioPlayer.seek(
                              Duration(milliseconds: value.round()),
                            ),
                    ),
                  ),
                  Text(
                    _formatAudioTime(_audioDuration),
                    style: const TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
              if (poi.audioUrl == null)
                const _DemoDataNotice(
                  message:
                      'Comprueba que este punto tenga una fila de tipo '
                      '"audio" en multimedia.',
                ),
            ],
          ),
          if (poi.supplementaryImageUrls.isNotEmpty) ...[
            const SizedBox(height: 14),
            _PoiImageCarousel(
              imageUrls: poi.supplementaryImageUrls,
              localAssetPaths: poi.localAssetPaths,
              color: poi.color,
            ),
          ],
          const SizedBox(height: 14),
          _SettingsSection(
            title: 'Contenido sin conexión',
            icon: Icons.download_rounded,
            children: [
              const Text(
                'La audioguía se guarda al reproducirla. El paquete de la pestaña Offline incluye todos los audios, imágenes y el mapa de Miculla.',
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isDownloaded ? null : widget.onDownload,
                  icon: Icon(
                    _isDownloaded
                        ? Icons.check_circle_outline_rounded
                        : Icons.download_rounded,
                  ),
                  label: Text(
                    _isDownloaded
                        ? 'Incluido en el paquete offline'
                        : 'Descargar paquete offline completo',
                  ),
                ),
              ),
              const _DemoDataNotice(
                message:
                    'Los archivos se conservan en el almacenamiento de la app '
                    'hasta que se eliminen sus datos o se desinstale.',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ReviewForm(
            nameController: _reviewNameController,
            controller: _reviewController,
            rating: _rating,
            reviews: _reviews,
            isLoading: _isLoadingReviews,
            isSubmitting: _isSubmittingReview,
            error: _reviewsError,
            canSubmit: widget.reviewRepository != null,
            onRatingChanged: (rating) => setState(() => _rating = rating),
            onSubmit: _submitReview,
            onRetry: _loadReviews,
          ),
          const SizedBox(height: 18),
          const Text(
            'Las reseñas enviadas se mostrarán después de su aprobación.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _PoiCoverImage extends StatelessWidget {
  const _PoiCoverImage({required this.poi});

  final Poi poi;

  @override
  Widget build(BuildContext context) {
    final imageUrl = poi.coverImageUrl;
    final localPath = imageUrl == null ? null : poi.localAssetPaths[imageUrl];
    return Container(
      height: 210,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: poi.color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: imageUrl == null
          ? _PoiImagePlaceholder(icon: poi.icon)
          : localPath != null
          ? Image.file(
              File(localPath),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _PoiImagePlaceholder(icon: poi.icon),
            )
          : Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _PoiImagePlaceholder(icon: poi.icon),
            ),
    );
  }
}

class _PoiImageCarousel extends StatelessWidget {
  const _PoiImageCarousel({
    required this.imageUrls,
    required this.localAssetPaths,
    required this.color,
  });

  final List<String> imageUrls;
  final Map<String, String> localAssetPaths;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 9),
          child: Text(
            'Imágenes complementarias',
            style: TextStyle(
              color: _charcoal,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: imageUrls.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) => ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 220,
                child: _imageFor(imageUrls[index], color),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _imageFor(String imageUrl, Color color) {
    final localPath = localAssetPaths[imageUrl];
    if (localPath != null) {
      return Image.file(
        File(localPath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _PoiImagePlaceholder(
          icon: Icons.broken_image_outlined,
          backgroundColor: color,
        ),
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _PoiImagePlaceholder(
        icon: Icons.broken_image_outlined,
        backgroundColor: color,
      ),
    );
  }
}

class _PoiImagePlaceholder extends StatelessWidget {
  const _PoiImagePlaceholder({required this.icon, this.backgroundColor});

  final IconData icon;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColor ?? Colors.transparent,
      child: Center(
        child: Icon(icon, size: 68, color: Colors.white.withValues(alpha: 0.9)),
      ),
    );
  }
}

class _ReviewForm extends StatelessWidget {
  const _ReviewForm({
    required this.nameController,
    required this.controller,
    required this.rating,
    required this.reviews,
    required this.isLoading,
    required this.isSubmitting,
    required this.error,
    required this.canSubmit,
    required this.onRatingChanged,
    required this.onSubmit,
    required this.onRetry,
  });

  final TextEditingController nameController;
  final TextEditingController controller;
  final int rating;
  final List<PoiReview> reviews;
  final bool isLoading;
  final bool isSubmitting;
  final String? error;
  final bool canSubmit;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback? onSubmit;
  final VoidCallback onRetry;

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
          key: const Key('review-author-name'),
          controller: nameController,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Tu nombre',
            hintText: '¿Cómo te llamas?',
            border: OutlineInputBorder(),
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
            onPressed: isSubmitting ? null : onSubmit,
            icon: isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(isSubmitting ? 'Enviando…' : 'Enviar reseña'),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          canSubmit
              ? 'Tu reseña será revisada antes de publicarse.'
              : 'Configura Supabase para poder enviar reseñas.',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        if (isLoading) ...[
          const SizedBox(height: 12),
          const Center(child: CircularProgressIndicator()),
        ] else if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: _clayDark)),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ] else if (reviews.isEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Todavía no hay reseñas aprobadas.',
            style: TextStyle(color: _muted),
          ),
        ] else ...[
          const SizedBox(height: 13),
          const Divider(),
          for (final review in reviews)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: _sand,
                child: Icon(Icons.person_outline, color: _clayDark),
              ),
              title: Text('${review.rating}/5 · ${review.authorName}'),
              subtitle: Text(
                '${review.comment}\nPublicado el '
                '${review.createdAt.day.toString().padLeft(2, '0')}/'
                '${review.createdAt.month.toString().padLeft(2, '0')}/'
                '${review.createdAt.year}',
              ),
            ),
        ],
      ],
    );
  }
}
