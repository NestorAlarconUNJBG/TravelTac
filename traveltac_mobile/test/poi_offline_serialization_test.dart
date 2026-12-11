import 'package:flutter_test/flutter_test.dart';
import 'package:traveltac_mobile/models/poi.dart';

void main() {
  test('retains every audio and image through the offline manifest', () {
    final poi = Poi.fromSupabase(
      {
        'id': 42,
        'nombre': 'Complejo de Miculla',
        'latitud': -17.941,
        'longitud': -70.112,
        'radio_geocerca_m': 50,
      },
      categoryName: 'Arqueología',
      mediaRows: [
        {'tipo': 'audio', 'url_storage': 'https://example.test/a.mp3'},
        {'tipo': 'audio', 'url_storage': 'https://example.test/b.mp3'},
        {'tipo': 'portada', 'url_storage': 'https://example.test/cover.jpg'},
        {'tipo': 'imagen', 'url_storage': 'https://example.test/gallery.jpg'},
      ],
    );

    final restored = Poi.fromOfflineJson(poi.toOfflineJson());

    expect(restored.audioUrl, 'https://example.test/a.mp3');
    expect(restored.allAudioUrls, [
      'https://example.test/a.mp3',
      'https://example.test/b.mp3',
    ]);
    expect(restored.allImageUrls, [
      'https://example.test/cover.jpg',
      'https://example.test/gallery.jpg',
    ]);
    expect(restored.downloadableAssets, hasLength(4));
  });
}
