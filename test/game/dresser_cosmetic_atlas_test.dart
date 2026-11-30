// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/game/dresser_cosmetic_atlas_test.dart
//
// Pins the optional dresser raster atlas contract: 1024x1024, 4x4 x 256px,
// 16 real catalog ids, frame 0 as the reduced-motion static pose.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/pet_cosmetic_catalog.dart';
import 'package:recovery_for_all/widgets/game_sprite_stage.dart';

void main() {
  test('dresser atlas keeps the shared 4x4 sprite contract', () {
    expect(DresserCosmeticAtlasConfig.asset,
        'assets/game/sprites/dresser_cosmetics_v1.png');
    expect(DresserCosmeticAtlasConfig.columns, 4);
    expect(DresserCosmeticAtlasConfig.rows, 4);
    expect(DresserCosmeticAtlasConfig.frameSize, 256.0);
    expect(DresserCosmeticAtlasConfig.totalFrames, 16);
    expect(DresserCosmeticAtlasConfig.staticFrame, 0);
  });

  test('all 16 atlas cells are unique, real catalog cosmetics', () {
    final ids = DresserCosmeticAtlasConfig.cosmeticIds;
    expect(ids.length, DresserCosmeticAtlasConfig.totalFrames);
    expect(ids.toSet().length, ids.length);
    final catalogIds = PetCosmeticCatalog.all.map((c) => c.id).toSet();
    for (final id in ids) {
      expect(catalogIds.contains(id), isTrue, reason: 'unknown cosmetic $id');
    }
  });

  test('PNG is a 1024x1024 RGBA atlas within the size budget', () {
    final file = File(DresserCosmeticAtlasConfig.asset);
    expect(file.existsSync(), isTrue);
    final bytes = file.readAsBytesSync();
    expect(bytes.length, lessThanOrEqualTo(1536 * 1024));
    expect(bytes.sublist(0, 8),
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    // IHDR: width and height are big-endian 32-bit at offsets 16 and 20.
    final width = (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
    final height = (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
    expect(width, 1024);
    expect(height, 1024);
    expect(bytes[25], 6, reason: 'atlas must be RGBA (colour type 6)');
  });
}
