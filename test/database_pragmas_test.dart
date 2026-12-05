// test/database_pragmas_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Connection-pragma coverage (adversarial audit M7).
//
// `openEncryptedDatabaseConnection`'s `NativeDatabase` `setup` must set
// `journal_mode = WAL`, `synchronous = NORMAL`, `busy_timeout = 5000` and
// `cache_size = -64000` on the production connection. Before M7 it set
// only `PRAGMA key` / `cipher_page_size` / `kdf_iter`, so stock SQLite
// defaults applied (DELETE journal, synchronous FULL, busy_timeout 0,
// ~2 MB cache) and any second connection failed immediately with
// "database is locked" instead of waiting 5s.
//
// The test opens through the production `RecoveryDatabase.openEncrypted`
// path — not `NativeDatabase.memory`, which bypasses `setup` — and reads
// the four values back with `PRAGMA` selects.
//
// Run: flutter test test/database_pragmas_test.dart

import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';

void main() {
  test(
    'openEncrypted sets WAL / synchronous NORMAL / busy_timeout 5000 / cache_size -64000',
    () async {
      const testDbKey =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final tempDir =
          await Directory.systemTemp.createTemp('rf_db_pragmas_');
      final dbFile = File(
          '${tempDir.path}${Platform.pathSeparator}recovery_companion_secure.db');
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({
        'recovery_db_sqlcipher_key_v1': testDbKey,
      });

      final db = RecoveryDatabase.openEncrypted(
        file: dbFile,
        storage: const FlutterSecureStorage(),
      );
      addTearDown(() async {
        try {
          await db.close();
        } catch (_) {}
        if (tempDir.existsSync()) {
          try {
            tempDir.deleteSync(recursive: true);
          } catch (_) {}
        }
      });

      // Force the LazyDatabase open so `NativeDatabase` `setup` runs.
      await db.customStatement('SELECT 1');

      final journalMode = (await db
              .customSelect('PRAGMA journal_mode')
              .getSingle())
          .data['journal_mode'];
      expect(journalMode, equals('wal'));

      // PRAGMA synchronous returns 0=OFF, 1=NORMAL, 2=FULL, 3=EXTRA.
      final synchronous = (await db
              .customSelect('PRAGMA synchronous')
              .getSingle())
          .data['synchronous'];
      expect(synchronous, equals(1));

      // NOTE: `PRAGMA busy_timeout` reports its value under the column
      // name `timeout`, not `busy_timeout`.
      final busyTimeout = (await db
              .customSelect('PRAGMA busy_timeout')
              .getSingle())
          .data['timeout'];
      expect(busyTimeout, equals(5000));

      // Negative cache_size is KiB, so -64000 is a 64 MB page cache.
      final cacheSize =
          (await db.customSelect('PRAGMA cache_size').getSingle())
              .data['cache_size'];
      expect(cacheSize, equals(-64000));
    },
  );
}
