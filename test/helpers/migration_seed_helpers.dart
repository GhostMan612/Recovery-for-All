// test/helpers/migration_seed_helpers.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Shared rollback-seeder helpers for the migration tests.
//
// Q22: this file is the ONE place the rollback seeders live. It was
// extracted from the duplicated `_stripV18ForeignKeys` in
// `test/schema_migration_test.dart` and
// `test/play_store_upgrade_preservation_test.dart` — two copies of the
// same inverse-migration was two places for the AGENTS.md seeder rule
// ("every rollback seeder must drop the new objects too") to be
// violated. A schema change touches this file once and both suites see
// it; never re-copy the body back into a test file.

import 'package:recovery_for_all/database/recovery_database.dart';

/// Strips the v18 foreign keys, rebuilding the five child tables to their
/// pre-v18 definitions (identical columns, no FK clause).
///
/// Exact inverse of the v18 block in `recovery_database.dart`: the rollback
/// seeders open the CURRENT schema (which `onCreate` builds with the
/// v18 constraints) and then subtract what each `if (from < N)` block adds.
/// A v12/v1/v16/v17 database that still carries v18 constraints is not that
/// version at all — and a v18 block that silently no-ops would then pass
/// those groups, the exact hole M10 documents for v17. Must run FIRST in a
/// seeder, while all five tables still exist (later rollback steps drop some
/// of them). Indexes dropped with the tables are recreated from the generated
/// definitions.
Future<void> stripV18ForeignKeys(RecoveryDatabase seed) async {
  await seed.customStatement('DROP TABLE IF EXISTS pet_events_no_fk');
  await seed.customStatement(
    'CREATE TABLE pet_events_no_fk ('
    'id TEXT NOT NULL, '
    'pet_id TEXT NOT NULL, '
    'event_type TEXT NOT NULL, '
    'sparks_delta INTEGER NOT NULL DEFAULT 0, '
    'timestamp INTEGER NOT NULL, '
    'meta_json TEXT, '
    'PRIMARY KEY (id))',
  );
  await seed.customStatement(
    'INSERT INTO pet_events_no_fk '
    '(id, pet_id, event_type, sparks_delta, timestamp, meta_json) '
    'SELECT id, pet_id, event_type, sparks_delta, timestamp, meta_json '
    'FROM pet_events',
  );
  await seed.customStatement('DROP TABLE pet_events');
  await seed.customStatement(
      'ALTER TABLE pet_events_no_fk RENAME TO pet_events');
  await seed.customStatement(
      'CREATE INDEX idx_pet_events_pet_ts ON pet_events (pet_id, timestamp)');

  await seed.customStatement('DROP TABLE IF EXISTS counter_lapses_no_fk');
  await seed.customStatement(
    'CREATE TABLE counter_lapses_no_fk ('
    'id TEXT NOT NULL, '
    'counter_id TEXT NOT NULL, '
    'label TEXT NOT NULL, '
    'prior_start_ms INTEGER NOT NULL, '
    'lapse_ms INTEGER NOT NULL, '
    'prior_days INTEGER NOT NULL, '
    "halt_flags_json TEXT NOT NULL DEFAULT '[]', "
    "note_encrypted TEXT NOT NULL DEFAULT '', "
    'PRIMARY KEY (id))',
  );
  await seed.customStatement(
    'INSERT INTO counter_lapses_no_fk '
    '(id, counter_id, label, prior_start_ms, lapse_ms, prior_days, '
    'halt_flags_json, note_encrypted) '
    'SELECT id, counter_id, label, prior_start_ms, lapse_ms, prior_days, '
    'halt_flags_json, note_encrypted '
    'FROM counter_lapses',
  );
  await seed.customStatement('DROP TABLE counter_lapses');
  await seed.customStatement(
      'ALTER TABLE counter_lapses_no_fk RENAME TO counter_lapses');
  await seed.customStatement(
      'CREATE INDEX idx_lapse_counter_ts ON counter_lapses (counter_id, lapse_ms)');

  await seed
      .customStatement('DROP TABLE IF EXISTS raid_damage_receipts_no_fk');
  await seed.customStatement(
    'CREATE TABLE raid_damage_receipts_no_fk ('
    'raid_id TEXT NOT NULL, '
    'event_id TEXT NOT NULL, '
    'damage INTEGER NOT NULL, '
    'applied_at INTEGER NOT NULL, '
    'PRIMARY KEY (raid_id, event_id))',
  );
  await seed.customStatement(
    'INSERT INTO raid_damage_receipts_no_fk '
    '(raid_id, event_id, damage, applied_at) '
    'SELECT raid_id, event_id, damage, applied_at '
    'FROM raid_damage_receipts',
  );
  await seed.customStatement('DROP TABLE raid_damage_receipts');
  await seed.customStatement(
      'ALTER TABLE raid_damage_receipts_no_fk RENAME TO raid_damage_receipts');

  await seed
      .customStatement('DROP TABLE IF EXISTS raid_victory_receipts_no_fk');
  await seed.customStatement(
    'CREATE TABLE raid_victory_receipts_no_fk ('
    'raid_id TEXT NOT NULL, '
    'victory_xp INTEGER NOT NULL, '
    'awarded_at INTEGER NOT NULL, '
    'PRIMARY KEY (raid_id))',
  );
  await seed.customStatement(
    'INSERT INTO raid_victory_receipts_no_fk '
    '(raid_id, victory_xp, awarded_at) '
    'SELECT raid_id, victory_xp, awarded_at '
    'FROM raid_victory_receipts',
  );
  await seed.customStatement('DROP TABLE raid_victory_receipts');
  await seed.customStatement(
      'ALTER TABLE raid_victory_receipts_no_fk RENAME TO raid_victory_receipts');

  await seed.customStatement('DROP TABLE IF EXISTS reward_receipts_no_fk');
  await seed.customStatement(
    'CREATE TABLE reward_receipts_no_fk ('
    'event_id TEXT NOT NULL, '
    'xp INTEGER NOT NULL, '
    'sparks INTEGER NOT NULL, '
    'status TEXT NOT NULL, '
    'policy_version INTEGER NOT NULL DEFAULT 1, '
    'awarded_at INTEGER NOT NULL, '
    'PRIMARY KEY (event_id))',
  );
  await seed.customStatement(
    'INSERT INTO reward_receipts_no_fk '
    '(event_id, xp, sparks, status, policy_version, awarded_at) '
    'SELECT event_id, xp, sparks, status, policy_version, awarded_at '
    'FROM reward_receipts',
  );
  await seed.customStatement('DROP TABLE reward_receipts');
  await seed.customStatement(
      'ALTER TABLE reward_receipts_no_fk RENAME TO reward_receipts');
}
