import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart'
    as vector_renderer;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the bundled Miculla style parses with the OpenMapTiles source',
    () async {
      final styleJson = jsonDecode(
        await rootBundle.loadString('assets/miculla_map_style.json'),
      );

      final theme = vector_renderer.ThemeReader().read(
        styleJson as Map<String, dynamic>,
      );

      expect(theme.tileSources, contains('openmaptiles'));
      expect(theme.layers, isNotEmpty);
    },
  );

  test('an empty vector tile is a valid tile without features', () {
    final tile = vector_renderer.VectorTileReader().read(Uint8List(0));

    expect(tile.layers, isEmpty);
  });
}
