import 'package:supabase_flutter/supabase_flutter.dart';

class UsageStatisticsRepository {
  const UsageStatisticsRepository(this._client);

  final SupabaseClient _client;

  Future<void> recordPoiView(String poiId) async {
    final id = int.tryParse(poiId);
    if (id == null) {
      throw FormatException('El identificador del punto no es válido: $poiId');
    }

    await _client.rpc(
      'traveltac_registrar_vista_poi',
      params: {'p_poi_id': id},
    );
  }

  Future<void> recordAudioPlayback(String multimediaId) async {
    final id = int.tryParse(multimediaId);
    if (id == null) {
      throw FormatException(
        'El identificador de la audioguía no es válido: $multimediaId',
      );
    }

    await _client.rpc(
      'traveltac_registrar_reproduccion_audio',
      params: {'p_multimedia_id': id},
    );
  }
}
