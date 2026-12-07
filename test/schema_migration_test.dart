// ============================================================
// As Above, So Below. As Within, So Without.
// ============================================================

// Schema migration coverage for a POPULATED database.
//
// Every other test in this repo opens a fresh in-memory database, which means
// `onCreate` runs and `onUpgrade` NEVER runs. So the entire upgrade path — the
// code every existing user executes on first launch after an update — had zero
// coverage. This file closes that.
//
// The bug class is not hypothetical here: v3 -> v6 left the journal PIN
// hash/salt keys present-but-empty, which made `hasPin()` return true and locked
// real users out of their own journals. That shipped to real devices through a
// migration nobody had executed in a test.
//
// DESIGN: no hand-written old DDL.
//
// The obvious way to test a migration is to paste the old CREATE TABLE
// statements. That version of the test rots immediately: the hand-written schema
// is a second source of truth that stops matching the real one, and then the
// test is exercising a schema the app never had. Instead this file lets DRIFT
// build the authoritative current schema, then subtracts precisely what each
// `if (from < N)` block adds. The subtraction is the exact inverse of the
// migration, so the two cannot silently disagree: if someone adds a column to
// a migration block, these DROPs stop matching and the test fails loudly rather
// than passing against a fiction.
//
// This also means v12 is the correct thing to test alongside the newer
// sources below: v18 is the version that just shipped, and v12 is what a
// large share of real installs are still sitting on, so the v12 group is the
// path most users take. The v14, v15 and v16 groups cover the installs that
// shipped after v12, one source version each.

import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor, Value, Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/database/recovery_database.dart';

/// Builds a database that is byte-for-byte v12 with realistic rows in it, and
/// hands back the file. The caller reopens it with [RecoveryDatabase], which is
/// what triggers the real `onUpgrade(12 -> 13)`.
Future<File> _seedPopulatedV12() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');

  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  // drift 2.31.0's GeneratedDatabase has no `isClosed`, so track it ourselves
  // rather than guessing at close() idempotency.
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  // Force the connection open so `onCreate` runs and the authoritative v14
  // schema exists.
  await seed.customStatement('SELECT 1');

  // Strip the v18 constraints first: `onCreate` built them, and a v12
  // database must not contain them (see _stripV18ForeignKeys).
  await _stripV18ForeignKeys(seed);

  // --- Roll back to exactly v12 -------------------------------------------------
  // Inverse of v18, v17, v16, v15, v14 and v13 blocks in recovery_database.dart.
  await seed.customStatement('DROP INDEX IF EXISTS idx_sync_outbox_owner_seq');
  await seed.customStatement('DROP TABLE IF EXISTS sync_outbox_entries');
  await seed.customStatement('DROP TABLE IF EXISTS support_tickets');
  await seed
      .customStatement('ALTER TABLE journal_entries DROP COLUMN labels_encrypted');
  await seed.customStatement('DROP INDEX IF EXISTS idx_craving_ts');
  await seed.customStatement('DROP INDEX IF EXISTS idx_lapse_counter_ts');
  await seed.customStatement('DROP TABLE IF EXISTS craving_logs');
  await seed.customStatement('DROP TABLE IF EXISTS counter_lapses');
  await seed.customStatement('DROP TABLE IF EXISTS encrypted_worksheets');
  await seed.customStatement('DROP TABLE IF EXISTS metaprogression_states');
  await seed.customStatement('DROP INDEX IF EXISTS idx_circle_outbox_status');
  await seed.customStatement('DROP TABLE IF EXISTS circle_outbox_entries');
  await seed.customStatement('DROP TABLE IF EXISTS raid_victory_receipts');
  await seed.customStatement('DROP TABLE IF EXISTS raid_damage_receipts');
  await seed.customStatement('DROP TABLE IF EXISTS reward_receipts');
  await seed.customStatement('DROP TABLE IF EXISTS recovery_actions');

  await seed.customStatement('DROP INDEX IF EXISTS idx_sync_key_ts');
  await seed.customStatement('ALTER TABLE fellowship_syncs DROP COLUMN role');
  await seed
      .customStatement('ALTER TABLE fellowship_syncs DROP COLUMN attested');
  await seed.customStatement(
      'ALTER TABLE fellowship_syncs DROP COLUMN peer_key_b64');

  // --- Populate it the way a real install would ---------------------------------
  // Two pre-attestation handshakes. These are the rows that make XP farmable if
  // the migration breaks them.
  await seed.customStatement(
    "INSERT INTO fellowship_syncs (id, peer_alias, timestamp, xp_awarded) "
    "VALUES ('old-1', 'BrightOak', 1700000000000, 50)",
  );
  await seed.customStatement(
    "INSERT INTO fellowship_syncs (id, peer_alias, timestamp, xp_awarded) "
    "VALUES ('old-2', 'MapleAsh', 1700000500000, 50)",
  );

  // Unrelated user data. The migration runs `PRAGMA foreign_keys = OFF` inside a
  // transaction; if anything in that path is destructive, THIS is what a user
  // loses. Losing a journal is unrecoverable.
  await seed.customStatement(
    "INSERT INTO profiles (id, created_at, selected_goals, active_paths) "
    "VALUES ('me', 1690000000000, '[\"quit\"]', '[\"aa\"]')",
  );
  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  await seed.customStatement(
    "INSERT INTO counters (id, label, start_date_time) "
    "VALUES ('c-1', 'Clean Time', 1690000002000)",
  );

  // The one line that turns a v13 database into a v12 database. Drift reads the
  // version from `PRAGMA user_version`, exactly as it will on a real upgrade.
  await seed.customStatement('PRAGMA user_version = 12');
  seedClosed = true;
  await seed.close();

  return file;
}

/// Builds a database that is byte-for-byte **v1** with realistic rows in it.
///
/// This is the exact inverse of all eighteen `if (from < N)` blocks, applied in
/// reverse dependency order:
///
///   REBUILD   the five v18 child tables without their foreign keys
///   DROP INDEX  every one of the eight (v12 adds seven, v13 adds one)
///   DROP TABLE  the seven the migration creates
///               (v2 weekly_goals, v3 wellness_check_ins, v5 recovery_pets +
///                pet_events, v7 feed_posts, v10 fellowship_syncs,
///                v11 active_raids)
///   DROP COLUMN profiles.selected_values   (v2)
///                 profiles.sponsor_phone   (v4)
///                 profiles.custom_help_phone(v4)
///                 profiles.personality_json(v6)
///                 counters.daily_cost       (v8)
///
/// What is left is the v1 schema: profiles, counters, journal_entries and
/// constellation_points. If an eighteenth block is added without updating this
/// function, the test stops exercising v1 and the DROPs stop being an inverse —
/// which is the same "second source of truth" trap the v12 seeder avoids, one
/// level up.
Future<File> _seedPopulatedV1() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v1_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');

  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  await seed.customStatement('SELECT 1');

  // Strip the v18 constraints first: `onCreate` built them, and a v1
  // database must not contain them (see _stripV18ForeignKeys).
  await _stripV18ForeignKeys(seed);

  // Indexes first: they belong to tables that are about to be dropped.
  for (final i in const [
    'idx_sync_outbox_owner_seq',
    'idx_circle_outbox_status',
    'idx_sync_key_ts',
    'idx_sync_peer_ts',
    'idx_points_ts',
    'idx_craving_ts',
    'idx_lapse_counter_ts',
    'idx_journal_ts',
    'idx_checkin_ts',
    'idx_feed_status_created',
    'idx_feed_flag',
    'idx_pet_events_pet_ts',
  ]) {
    await seed.customStatement('DROP INDEX IF EXISTS $i');
  }

  // Tables the migration is responsible for creating.
  for (final t in const [
    'sync_outbox_entries',
    'support_tickets',
    'craving_logs',
    'counter_lapses',
    'encrypted_worksheets',
    'metaprogression_states',
    'circle_outbox_entries',
    'raid_victory_receipts',
    'raid_damage_receipts',
    'reward_receipts',
    'recovery_actions',
    'active_raids',
    'fellowship_syncs',
    'feed_posts',
    'pet_events',
    'recovery_pets',
    'wellness_check_ins',
    'weekly_goals',
  ]) {
    await seed.customStatement('DROP TABLE IF EXISTS $t');
  }

  // Columns added to tables that DID exist at v1. Dropping the whole table
  // instead would throw away the rows, and the rows are the entire point.
  await seed
      .customStatement('ALTER TABLE profiles DROP COLUMN personality_json');
  await seed
      .customStatement('ALTER TABLE profiles DROP COLUMN custom_help_phone');
  await seed
      .customStatement('ALTER TABLE profiles DROP COLUMN sponsor_phone');
  await seed
      .customStatement('ALTER TABLE profiles DROP COLUMN selected_values');
  await seed.customStatement('ALTER TABLE counters DROP COLUMN daily_cost');
  await seed
      .customStatement('ALTER TABLE journal_entries DROP COLUMN labels_encrypted');

  // --- Populate it the way a first-release install would -----------------------
  // One row in each of the four tables that existed at v1.
  await seed.customStatement(
    "INSERT INTO profiles (id, created_at, selected_goals, active_paths) "
    "VALUES ('me', 1690000000000, '[\"quit\"]', '[\"aa\"]')",
  );
  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  await seed.customStatement(
    "INSERT INTO counters (id, label, start_date_time) "
    "VALUES ('c-1', 'Clean Time', 1690000002000)",
  );
  await seed.customStatement(
    "INSERT INTO constellation_points "
    "(id, title, category, timestamp, position_x, position_y) "
    "VALUES ('cp-1', 'First Step', 'milestone', 1690000003000, 0.5, 0.5)",
  );

  await seed.customStatement('PRAGMA user_version = 1');
  seedClosed = true;
  await seed.close();

  return file;
}

/// Builds a database that is byte-for-byte **v14** with realistic rows in the
/// tables the v14 block created, and hands back the file.
///
/// Exact inverse of the v17, v16 and v15 blocks in recovery_database.dart:
/// the v14 tables (`recovery_actions`, `reward_receipts`,
/// `raid_damage_receipts`, `raid_victory_receipts`) stay, everything newer is
/// dropped. The caller reopens it with [RecoveryDatabase], which runs the
/// real `onUpgrade(14 -> 17)`.
Future<File> seedPopulatedV14() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v14_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');
  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  await seed.customStatement('SELECT 1');
  // Strip the v18 constraints first: `onCreate` built them, and a v14
  // database must not contain them (see _stripV18ForeignKeys). Without
  // this the orphan raid receipts below — `raid_id` 'raid-1' with no
  // `active_raids` parent, exactly what a real v14 database holds, since
  // v14 declared no foreign keys — trip `PRAGMA foreign_keys = ON` (set by
  // `beforeOpen`) with SqliteException 787 at seed time, before the
  // migration under test ever runs.
  await _stripV18ForeignKeys(seed);
  // Inverse of the v17 block.
  await seed.customStatement('DROP INDEX IF EXISTS idx_sync_outbox_owner_seq');
  await seed.customStatement('DROP TABLE IF EXISTS sync_outbox_entries');
  await seed.customStatement('DROP TABLE IF EXISTS support_tickets');
  await seed
      .customStatement('ALTER TABLE journal_entries DROP COLUMN labels_encrypted');
  // Inverse of the v16 block.
  await seed.customStatement('DROP INDEX IF EXISTS idx_craving_ts');
  await seed.customStatement('DROP INDEX IF EXISTS idx_lapse_counter_ts');
  await seed.customStatement('DROP TABLE IF EXISTS craving_logs');
  await seed.customStatement('DROP TABLE IF EXISTS counter_lapses');
  await seed.customStatement('DROP TABLE IF EXISTS encrypted_worksheets');
  await seed.customStatement('DROP TABLE IF EXISTS metaprogression_states');
  // Inverse of the v15 block.
  await seed.customStatement('DROP INDEX IF EXISTS idx_circle_outbox_status');
  await seed.customStatement('DROP TABLE IF EXISTS circle_outbox_entries');

  // One row in each v14 table: a committed action, its reward receipt, and
  // the raid receipts that reference it. If the v15/v16/v17 hops dropped or
  // rewrote any of these, the reward ledger would silently re-issue.
  await seed.customStatement(
    "INSERT INTO recovery_actions (event_id, action_type, created_at_utc_ms, origin, proof_tier) "
    "VALUES ('act-1', 'journal', 1700000000000, 'journal_screen', 'verified')",
  );
  await seed.customStatement(
    "INSERT INTO reward_receipts (event_id, xp, sparks, status, awarded_at) "
    "VALUES ('act-1', 10, 5, 'granted', 1700000001000)",
  );
  await seed.customStatement(
    "INSERT INTO raid_damage_receipts (raid_id, event_id, damage, applied_at) "
    "VALUES ('raid-1', 'act-1', 25, 1700000002000)",
  );
  await seed.customStatement(
    "INSERT INTO raid_victory_receipts (raid_id, victory_xp, awarded_at) "
    "VALUES ('raid-1', 100, 1700000003000)",
  );
  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  await seed.customStatement('PRAGMA user_version = 14');
  seedClosed = true;
  await seed.close();
  return file;
}

/// Builds a database that is byte-for-byte **v15** with realistic rows in the
/// tables the v14 and v15 blocks created.
///
/// Exact inverse of the v17 and v16 blocks; the v14 rows are seeded exactly
/// as in [seedPopulatedV14] plus one `circle_outbox_entries` row, so the v15
/// group proves the v14 rows survive the v16/v17 hops AND the v15 row survives
/// the v16/v17 hops.
Future<File> seedPopulatedV15() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v15_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');
  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  await seed.customStatement('SELECT 1');
  // Strip the v18 constraints first: `onCreate` built them, and a v15
  // database must not contain them (see _stripV18ForeignKeys). Without
  // this the orphan raid receipts below — `raid_id` 'raid-1' with no
  // `active_raids` parent, exactly what a real v15 database holds, since
  // v15 declared no foreign keys — trip `PRAGMA foreign_keys = ON` (set by
  // `beforeOpen`) with SqliteException 787 at seed time, before the
  // migration under test ever runs.
  await _stripV18ForeignKeys(seed);
  // Inverse of the v17 block.
  await seed.customStatement('DROP INDEX IF EXISTS idx_sync_outbox_owner_seq');
  await seed.customStatement('DROP TABLE IF EXISTS sync_outbox_entries');
  await seed.customStatement('DROP TABLE IF EXISTS support_tickets');
  await seed
      .customStatement('ALTER TABLE journal_entries DROP COLUMN labels_encrypted');
  // Inverse of the v19 block: a v15 database must not carry attempt_count.
  await seed.customStatement(
      'ALTER TABLE circle_outbox_entries DROP COLUMN attempt_count');
  // Inverse of the v16 block.
  await seed.customStatement('DROP INDEX IF EXISTS idx_craving_ts');
  await seed.customStatement('DROP INDEX IF EXISTS idx_lapse_counter_ts');
  await seed.customStatement('DROP TABLE IF EXISTS craving_logs');
  await seed.customStatement('DROP TABLE IF EXISTS counter_lapses');
  await seed.customStatement('DROP TABLE IF EXISTS encrypted_worksheets');
  await seed.customStatement('DROP TABLE IF EXISTS metaprogression_states');

  await seed.customStatement(
    "INSERT INTO recovery_actions (event_id, action_type, created_at_utc_ms, origin, proof_tier) "
    "VALUES ('act-1', 'journal', 1700000000000, 'journal_screen', 'verified')",
  );
  await seed.customStatement(
    "INSERT INTO reward_receipts (event_id, xp, sparks, status, awarded_at) "
    "VALUES ('act-1', 10, 5, 'granted', 1700000001000)",
  );
  await seed.customStatement(
    "INSERT INTO raid_damage_receipts (raid_id, event_id, damage, applied_at) "
    "VALUES ('raid-1', 'act-1', 25, 1700000002000)",
  );
  await seed.customStatement(
    "INSERT INTO raid_victory_receipts (raid_id, victory_xp, awarded_at) "
    "VALUES ('raid-1', 100, 1700000003000)",
  );
  // One pending circle outbox entry: a feed post queued for sync. If the
  // v16/v17 hops dropped it, a user's queued share would vanish silently.
  await seed.customStatement(
    "INSERT INTO circle_outbox_entries (outbox_id, event_type, payload_json, status, created_at_utc_ms) "
    "VALUES ('ob-1', 'feed_post', '{\"id\":\"post-1\"}', 'pending', 1700000004000)",
  );
  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  await seed.customStatement('PRAGMA user_version = 15');
  seedClosed = true;
  await seed.close();
  return file;
}

Future<Set<String>> _indexesOn(RecoveryDatabase db, String table) async {
  final rows = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name=?",
        variables: [Variable<String>(table)],
      )
      .get();
  return rows.map((r) => r.read<String>('name')).toSet();
}

/// Strips the v18 foreign keys, rebuilding the five child tables to their
/// pre-v18 definitions (identical columns, no FK clause).
///
/// Exact inverse of the v18 block in `recovery_database.dart`: the rollback
/// seeders below open the CURRENT schema (which `onCreate` builds with the
/// v18 constraints) and then subtract what each `if (from < N)` block adds.
/// A v12/v1/v16/v17 database that still carries v18 constraints is not that
/// version at all — and a v18 block that silently no-ops would then pass
/// those groups, the exact hole M10 documents for v17. Must run FIRST in a
/// seeder, while all five tables still exist (later rollback steps drop some
/// of them). Indexes dropped with the tables are recreated from the generated
/// definitions.
Future<void> _stripV18ForeignKeys(RecoveryDatabase seed) async {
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

/// Builds a database that is byte-for-byte v17 with realistic rows in it,
/// hands back the file. The caller reopens it with [RecoveryDatabase], which
/// is what triggers the real `onUpgrade(17 -> 18)`.
///
/// The v17 seeder is the one that proves the v18 block itself runs: the v12
/// and v1 seeders below also traverse it, but only this group seeds rows in
/// every parent/child pair the v18 FKs constrain, so only this group can
/// tell a v18 block that silently no-ops from one that rebuilt the tables.
Future<File> _seedPopulatedV17() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v17_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');

  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  // Force the connection open so `onCreate` runs and the authoritative v19
  // schema exists, then strip exactly the v18 constraints back out.
  // Inverse of the v19 block: a v17 database must not carry attempt_count,
  // or the v19 block would silently no-op and the test would pass against a
  // fiction.
  await seed.customStatement(
      'ALTER TABLE circle_outbox_entries DROP COLUMN attempt_count');

  await seed.customStatement('SELECT 1');
  await _stripV18ForeignKeys(seed);

  // --- Populate it the way a real install would ---------------------------------
  // One parent row and its children for EVERY v18 foreign key, so the
  // migration must carry real rows across all five rebuilds.
  await seed.customStatement(
    "INSERT INTO profiles (id, created_at, selected_goals, active_paths) "
    "VALUES ('me', 1690000000000, '[\"quit\"]', '[\"aa\"]')",
  );
  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  await seed.customStatement(
    "INSERT INTO counters (id, label, start_date_time) "
    "VALUES ('c-1', 'Clean Time', 1690000002000)",
  );
  await seed.customStatement(
    "INSERT INTO recovery_pets (id, name, species_or_style, energy, bond, mood, sparks, unlocked_items, equipped_outfit, last_fed_at, created_at, equipped_slots_json, path_level, path_xp) "
    "VALUES ('active_pet', 'Shadow', 'ember_kit', 0.85, 0.90, 'happy', 450, '[\"starter_glow\"]', 'starter_glow', 1690000300000, 1680000000000, '{}', 4, 380)",
  );
  await seed.customStatement(
    "INSERT INTO pet_events (id, pet_id, event_type, timestamp, sparks_delta, meta_json) "
    "VALUES ('pe-1', 'active_pet', 'care', 1690000280000, 15, '{\"note\":\"Compassionate care check-in\"}')",
  );
  await seed.customStatement(
    "INSERT INTO pet_events (id, pet_id, event_type, timestamp, sparks_delta, meta_json) "
    "VALUES ('pe-2', 'active_pet', 'level_up', 1690000300000, 50, '{\"note\":\"Achieved Path Level 4\"}')",
  );
  await seed.customStatement(
    "INSERT INTO counter_lapses (id, counter_id, label, prior_start_ms, lapse_ms, prior_days, halt_flags_json, note_encrypted) "
    "VALUES ('cl-1', 'c-1', 'Clean Time', 1690000002000, 1690000500000, 3, '[]', '')",
  );
  await seed.customStatement(
    "INSERT INTO active_raids (id, boss_name, max_hp, current_hp, end_time, user_contribution) "
    "VALUES ('r-1', 'Isolation Demon', 100, 75, 1790000000000, 25)",
  );
  await seed.customStatement(
    "INSERT INTO recovery_actions (event_id, action_type, created_at_utc_ms, origin, proof_tier, synthetic, redacted_meta_json, schema_version) "
    "VALUES ('act-1', 'journal', 1690000400000, 'test', 'self_reported', 0, NULL, 1)",
  );
  await seed.customStatement(
    "INSERT INTO raid_damage_receipts (raid_id, event_id, damage, applied_at) "
    "VALUES ('r-1', 'act-1', 25, 1690000400000)",
  );
  await seed.customStatement(
    "INSERT INTO raid_victory_receipts (raid_id, victory_xp, awarded_at) "
    "VALUES ('r-1', 50, 1690000400000)",
  );
  await seed.customStatement(
    "INSERT INTO reward_receipts (event_id, xp, sparks, status, policy_version, awarded_at) "
    "VALUES ('act-1', 25, 15, 'granted', 1, 1690000400000)",
  );

  // The one line that turns a v18 database into a v17 database. Drift reads
  // the version from `PRAGMA user_version`, exactly as it will on a real upgrade.
  await seed.customStatement('PRAGMA user_version = 17');
  seedClosed = true;
  await seed.close();

  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

Future<File> seedPopulatedV16() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v16_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');
  final seed = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor);
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a failure.
      }
    }
  });

  await seed.customStatement('SELECT 1');
  // Strip the v18 constraints first: `onCreate` built them, and a v16
  // database must not contain them (see _stripV18ForeignKeys).
  await _stripV18ForeignKeys(seed);
  // Exact inverse of the v17 block, so the old schema cannot rot into a second
  // source of truth. Drift built the current schema for us.
  await seed.customStatement('DROP INDEX IF EXISTS idx_sync_outbox_owner_seq');
  await seed.customStatement('DROP TABLE IF EXISTS sync_outbox_entries');
  await seed.customStatement('DROP TABLE IF EXISTS support_tickets');
  await seed
      .customStatement('ALTER TABLE journal_entries DROP COLUMN labels_encrypted');
  // Inverse of the v19 block: a v16 database must not carry attempt_count.
  await seed.customStatement(
      'ALTER TABLE circle_outbox_entries DROP COLUMN attempt_count');

  await seed.customStatement(
    "INSERT INTO journal_entries (id, timestamp, mood_rating, content_encrypted) "
    "VALUES ('j-1', 1690000001000, 3, 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED')",
  );
  // One row in each v16 table. A craving log, a counter lapse, an encrypted
  // worksheet and a metaprogression state are all user history the v17 hop
  // must carry across untouched; before this, the v16 group seeded only the
  // journal row, so a v17 block that dropped any of these four tables would
  // still have passed.
  await seed.customStatement(
    "INSERT INTO craving_logs (id, created_at_utc_ms, substance, intensity_before, intensity_after, halt_flags_json, coping_tool, surf_seconds, note_encrypted) "
    "VALUES ('crave-1', 1700000000000, 'Alcohol', 7, 3, '[\"Tired\"]', 'Urge Surfing', 180, 'ENC2_test')",
  );
  await seed.customStatement(
    "INSERT INTO counter_lapses (id, counter_id, label, prior_start_ms, lapse_ms, prior_days) "
    "VALUES ('lapse-1', 'c-1', 'Clean Time', 1680000000000, 1690000000000, 115)",
  );
  await seed.customStatement(
    "INSERT INTO encrypted_worksheets (id, category, completed, updated_at_ms, payload_encrypted) "
    "VALUES ('ws-1', 'coping', 0, 1700000003000, 'ENC2_ws')",
  );
  await seed.customStatement(
    "INSERT INTO metaprogression_states (id, unlocked_relics_json, active_loadout_json, quest_states_json, weekly_arc_json, stats_json, updated_at_ms) "
    "VALUES ('meta-1', '[\"relic-1\"]', '[]', '{}', '{}', '{}', 1700000004000)",
  );
  await seed.customStatement('PRAGMA user_version = 16');
  seedClosed = true;
  await seed.close();
  return file;
}

group('v14 -> v19 migration on a populated database', () {
  late File file;
  late RecoveryDatabase db;

  setUp(() async {
    file = await seedPopulatedV14();
    db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    await db.customStatement('SELECT 1');
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> countRows(String table) async {
    final r = await db
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return r.read<int>('n');
  }

  test('lands on schema version 19', () async {
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });

  test('seeded v14 rows survive the v15, v16 and v17 hops', () async {
    expect(await countRows('recovery_actions'), 1);
    expect(await countRows('reward_receipts'), 1);
    expect(await countRows('raid_damage_receipts'), 1);
    expect(await countRows('raid_victory_receipts'), 1);

    final action = await db
        .customSelect(
          'SELECT action_type, origin, proof_tier FROM recovery_actions WHERE event_id = "act-1"',
        )
        .getSingle();
    expect(action.read<String>('action_type'), 'journal');
    expect(action.read<String>('origin'), 'journal_screen');
    expect(action.read<String>('proof_tier'), 'verified');

    final receipt = await db
        .customSelect(
          'SELECT xp, sparks, status FROM reward_receipts WHERE event_id = "act-1"',
        )
        .getSingle();
    expect(receipt.read<int>('xp'), 10);
    expect(receipt.read<int>('sparks'), 5);
    expect(receipt.read<String>('status'), 'granted');

    final damage = await db
        .customSelect(
          'SELECT damage FROM raid_damage_receipts WHERE raid_id = "raid-1"',
        )
        .getSingle();
    expect(damage.read<int>('damage'), 25);

    final victory = await db
        .customSelect(
          'SELECT victory_xp FROM raid_victory_receipts WHERE raid_id = "raid-1"',
        )
        .getSingle();
    expect(victory.read<int>('victory_xp'), 100);
  });

  test('journal ciphertext is byte-identical and labels come back null',
      () async {
    final row = await db.customSelect(
      'SELECT content_encrypted, labels_encrypted FROM journal_entries WHERE id = "j-1"',
    ).getSingle();
    expect(row.data['content_encrypted'],
        'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED');
    expect(row.data['labels_encrypted'], isNull);
  });

  test('v17 tables exist and are writable afterwards', () async {
    await db.into(db.supportTickets).insert(SupportTicketsCompanion.insert(
          id: 't-1',
          category: 'safety',
          status: 'faq',
          createdAtMs: 1,
          updatedAtMs: 1,
        ));
    await db.into(db.syncOutboxEntries).insert(SyncOutboxEntriesCompanion.insert(
          id: 'o-1',
          ownerKeyHash: 'owner-1',
          entityType: 'counter',
          entityId: 'c-1',
          deltaEncrypted: 'ENC2_test',
          sequence: 1,
          createdAtMs: 1,
        ));
    expect((await db.select(db.supportTickets).get()).single.id, 't-1');
    expect((await db.select(db.syncOutboxEntries).get()).single.id, 'o-1');
    expect(await _indexesOn(db, 'sync_outbox_entries'),
        contains('idx_sync_outbox_owner_seq'));
  });

  test('re-opening an already-migrated database is a no-op', () async {
    await db.close();
    final reopened =
        RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    addTearDown(() async {
      await reopened.close();
    });
    await reopened.customStatement('SELECT 1');
    final v = await reopened.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
    expect(
        (await reopened
                .customSelect('SELECT COUNT(*) AS n FROM recovery_actions')
                .getSingle())
            .read<int>('n'),
        1,
        reason: 'the v14 rows must still be there on the next cold start');
  });
});

group('v15 -> v19 migration on a populated database', () {
  late File file;
  late RecoveryDatabase db;

  setUp(() async {
    file = await seedPopulatedV15();
    db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    await db.customStatement('SELECT 1');
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> countRows(String table) async {
    final r = await db
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return r.read<int>('n');
  }

  test('lands on schema version 19', () async {
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });

  test('seeded v14 rows survive the v16 and v17 hops', () async {
    expect(await countRows('recovery_actions'), 1);
    expect(await countRows('reward_receipts'), 1);
    expect(await countRows('raid_damage_receipts'), 1);
    expect(await countRows('raid_victory_receipts'), 1);
    final receipt = await db
        .customSelect(
          'SELECT xp, sparks, status FROM reward_receipts WHERE event_id = "act-1"',
        )
        .getSingle();
    expect(receipt.read<int>('xp'), 10);
    expect(receipt.read<int>('sparks'), 5);
    expect(receipt.read<String>('status'), 'granted');
  });

  test('seeded v15 circle outbox row survives the v16 and v17 hops',
      () async {
    expect(await countRows('circle_outbox_entries'), 1);
    final row = await db
        .customSelect(
          'SELECT event_type, payload_json, status FROM circle_outbox_entries WHERE outbox_id = "ob-1"',
        )
        .getSingle();
    expect(row.read<String>('event_type'), 'feed_post');
    expect(row.read<String>('payload_json'), '{"id":"post-1"}');
    expect(row.read<String>('status'), 'pending');
    expect(await _indexesOn(db, 'circle_outbox_entries'),
        contains('idx_circle_outbox_status'));
  });

  test('journal ciphertext is byte-identical and labels come back null',
      () async {
    final row = await db.customSelect(
      'SELECT content_encrypted, labels_encrypted FROM journal_entries WHERE id = "j-1"',
    ).getSingle();
    expect(row.data['content_encrypted'],
        'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED');
    expect(row.data['labels_encrypted'], isNull);
  });

  test('v17 tables exist and are writable afterwards', () async {
    await db.into(db.supportTickets).insert(SupportTicketsCompanion.insert(
          id: 't-1',
          category: 'safety',
          status: 'faq',
          createdAtMs: 1,
          updatedAtMs: 1,
        ));
    await db.into(db.syncOutboxEntries).insert(SyncOutboxEntriesCompanion.insert(
          id: 'o-1',
          ownerKeyHash: 'owner-1',
          entityType: 'counter',
          entityId: 'c-1',
          deltaEncrypted: 'ENC2_test',
          sequence: 1,
          createdAtMs: 1,
        ));
    expect((await db.select(db.supportTickets).get()).single.id, 't-1');
    expect((await db.select(db.syncOutboxEntries).get()).single.id, 'o-1');
    expect(await _indexesOn(db, 'sync_outbox_entries'),
        contains('idx_sync_outbox_owner_seq'));
  });

  test('re-opening an already-migrated database is a no-op', () async {
    await db.close();
    final reopened =
        RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    addTearDown(() async {
      await reopened.close();
    });
    await reopened.customStatement('SELECT 1');
    final v = await reopened.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
    expect(
        (await reopened
                .customSelect(
                    'SELECT COUNT(*) AS n FROM circle_outbox_entries')
                .getSingle())
            .read<int>('n'),
        1,
        reason: 'the v15 outbox row must still be there on the next cold start');
  });
});

// V17 RED-PROOF (recorded in code, not just in prose).
//
// SESSION_HANDOFF.md, 2026-11-29 entry: the v16 -> v17 migration test was
// proven red by removing `createTable(supportTickets)` from the v17 block in
// `lib/database/recovery_database.dart` — the test failed with
// `no such table: support_tickets` — and the line was then restored. The same
// law as the v13 red-proof in AGENTS.md (removing
// `addColumn(peerKeyB64)` + `createIndex(idxSyncKeyTs)` turns the v12 group
// red in 3 places): a migration test that has never been observed failing is
// not evidence of anything. If the v17 block is ever edited, re-prove it the
// same way — delete one v17 statement at a time and confirm a test in the
// v14/v15/v16 groups above goes red before restoring it.
group('v16 -> v19 migration on a populated database', () {
  late File file;
  late RecoveryDatabase db;

  setUp(() async {
    file = await seedPopulatedV16();
    db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    await db.customStatement('SELECT 1');
  });

  tearDown(() async {
    await db.close();
  });

  test('lands on schema version 19', () async {
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });

  test('seeded v16 rows survive the v17 hop', () async {
    Future<int> countRows(String table) async {
      final r = await db
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      return r.read<int>('n');
    }

    expect(await countRows('craving_logs'), 1);
    expect(await countRows('counter_lapses'), 1);
    expect(await countRows('encrypted_worksheets'), 1);
    expect(await countRows('metaprogression_states'), 1);

    final craving = await db
        .customSelect(
          'SELECT substance, intensity_before, intensity_after, surf_seconds FROM craving_logs WHERE id = "crave-1"',
        )
        .getSingle();
    expect(craving.read<String>('substance'), 'Alcohol');
    expect(craving.read<int>('intensity_before'), 7);
    expect(craving.read<int>('intensity_after'), 3);
    expect(craving.read<int>('surf_seconds'), 180);

    final lapse = await db
        .customSelect(
          'SELECT counter_id, prior_days FROM counter_lapses WHERE id = "lapse-1"',
        )
        .getSingle();
    expect(lapse.read<String>('counter_id'), 'c-1');
    expect(lapse.read<int>('prior_days'), 115);

    final worksheet = await db
        .customSelect(
          'SELECT category, payload_encrypted FROM encrypted_worksheets WHERE id = "ws-1"',
        )
        .getSingle();
    expect(worksheet.read<String>('category'), 'coping');
    expect(worksheet.read<String>('payload_encrypted'), 'ENC2_ws');

    final meta = await db
        .customSelect(
          'SELECT unlocked_relics_json FROM metaprogression_states WHERE id = "meta-1"',
        )
        .getSingle();
    expect(meta.read<String>('unlocked_relics_json'), '["relic-1"]');

    expect(await _indexesOn(db, 'craving_logs'), contains('idx_craving_ts'));
    expect(await _indexesOn(db, 'counter_lapses'),
        contains('idx_lapse_counter_ts'));
  });

  test('journal ciphertext is byte-identical and labels come back null',
      () async {
    final row = await db.customSelect(
      'SELECT content_encrypted, labels_encrypted FROM journal_entries WHERE id = "j-1"',
    ).getSingle();
    expect(row.data['content_encrypted'],
        'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED');
    expect(row.data['labels_encrypted'], isNull);
  });

  test('v17 tables exist and are writable afterwards', () async {
    await db.into(db.supportTickets).insert(SupportTicketsCompanion.insert(
          id: 't-1',
          category: 'safety',
          status: 'faq',
          createdAtMs: 1,
          updatedAtMs: 1,
        ));
    await db.into(db.syncOutboxEntries).insert(SyncOutboxEntriesCompanion.insert(
          id: 'o-1',
          ownerKeyHash: 'owner-1',
          entityType: 'counter',
          entityId: 'c-1',
          deltaEncrypted: 'ENC2_test',
          sequence: 1,
          createdAtMs: 1,
        ));
    expect((await db.select(db.supportTickets).get()).single.id, 't-1');
    expect((await db.select(db.syncOutboxEntries).get()).single.id, 'o-1');
    expect(await _indexesOn(db, 'sync_outbox_entries'),
        contains('idx_sync_outbox_owner_seq'));
  });

  test('re-opening an already-migrated database is a no-op', () async {
    await db.close();
    final reopened =
        RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    addTearDown(() async {
      await reopened.close();
    });
    await reopened.customStatement('SELECT 1');
    final v = await reopened.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });
});

group('v17 -> v19 migration on a populated database', () {
  late File file;
  late RecoveryDatabase db;

  setUp(() async {
    file = await _seedPopulatedV17();
    db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    await db.customStatement('SELECT 1');
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> countRows(String table) async {
    final r = await db
        .customSelect('SELECT COUNT(*) AS n FROM $table')
        .getSingle();
    return r.read<int>('n');
  }

  /// `PRAGMA foreign_key_list(table)` rows as `from->to@parent:on_delete`.
  Future<Set<String>> foreignKeysOn(String table) async {
    final rows =
        await db.customSelect('PRAGMA foreign_key_list($table)').get();
    return rows
        .map((r) =>
            "${r.read<String>('from')}->${r.read<String>('to')}@${r.read<String>('table')}:${r.read<String>('on_delete')}")
        .toSet();
  }

  Future<List<Map<String, Object?>>> tableInfo(String table) async {
    final rows = await db.customSelect('PRAGMA table_info($table)').get();
    return rows.map((r) => r.data).toList();
  }

  test('lands on schema version 19', () async {
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
    expect(db.schemaVersion, 19);
  });

  test('keeps every pre-existing row — no data loss', () async {
    expect(await countRows('profiles'), 1);
    expect(await countRows('journal_entries'), 1);
    expect(await countRows('counters'), 1);
    expect(await countRows('recovery_pets'), 1);
    expect(await countRows('pet_events'), 2);
    expect(await countRows('counter_lapses'), 1);
    expect(await countRows('active_raids'), 1);
    expect(await countRows('recovery_actions'), 1);
    expect(await countRows('raid_damage_receipts'), 1);
    expect(await countRows('raid_victory_receipts'), 1);
    expect(await countRows('reward_receipts'), 1);

    // Spot values, not just counts: a rebuild that re-typed a column or
    // dropped a default would still count rows.
    final pet = await db.getPet('active_pet');
    expect(pet!.sparks, 450);
    expect(pet.pathXp, 380);
    expect((await db.getCounterLapses('c-1')).single.priorDays, 3);
    expect((await db.getRewardReceipt('act-1'))!.xp, 25);
    expect(await db.hasRaidDamageReceipt('r-1', 'act-1'), isTrue);
    expect(await db.hasRaidVictoryReceipt('r-1'), isTrue);
  });

  test('declares all five foreign keys with ON DELETE CASCADE', () async {
    expect(await foreignKeysOn('pet_events'),
        {'pet_id->id@recovery_pets:CASCADE'});
    expect(await foreignKeysOn('counter_lapses'),
        {'counter_id->id@counters:CASCADE'});
    expect(await foreignKeysOn('raid_damage_receipts'),
        {'raid_id->id@active_raids:CASCADE'});
    expect(await foreignKeysOn('raid_victory_receipts'),
        {'raid_id->id@active_raids:CASCADE'});
    expect(await foreignKeysOn('reward_receipts'),
        {'event_id->event_id@recovery_actions:CASCADE'});
    // And nothing else grew a constraint: the rebuild touched only the five
    // child tables, and `raid_damage_receipts.event_id` is deliberately NOT
    // a foreign key (direct `dealDamageForEvent` calls use synthetic ids).
    expect(await foreignKeysOn('journal_entries'), isEmpty);
    expect(await foreignKeysOn('recovery_actions'), isEmpty);
  });

  test('column shapes are unchanged by the rebuild', () async {
    final petEvents = await tableInfo('pet_events');
    expect(
        petEvents.map((c) => c['name']).toList(),
        ['id', 'pet_id', 'event_type', 'sparks_delta', 'timestamp', 'meta_json']);
    expect(petEvents[3]['dflt_value'], '0');
    expect(petEvents[5]['notnull'], 0);

    final lapses = await tableInfo('counter_lapses');
    expect(
        lapses.map((c) => c['name']).toList(),
        ['id', 'counter_id', 'label', 'prior_start_ms', 'lapse_ms', 'prior_days', 'halt_flags_json', 'note_encrypted']);
    expect(lapses[6]['dflt_value'], "'[]'");
    expect(lapses[7]['dflt_value'], "''");

    final damage = await tableInfo('raid_damage_receipts');
    expect(damage.map((c) => c['name']).toList(),
        ['raid_id', 'event_id', 'damage', 'applied_at']);
    expect(damage[0]['pk'], 1);
    expect(damage[1]['pk'], 2);

    expect((await tableInfo('raid_victory_receipts'))
        .map((c) => c['name'])
        .toList(), ['raid_id', 'victory_xp', 'awarded_at']);

    final receipts = await tableInfo('reward_receipts');
    expect(
        receipts.map((c) => c['name']).toList(),
        ['event_id', 'xp', 'sparks', 'status', 'policy_version', 'awarded_at']);
    expect(receipts[4]['dflt_value'], '1');
  });

  test('indexes survive the rebuild', () async {
    expect(await _indexesOn(db, 'pet_events'),
        contains('idx_pet_events_pet_ts'));
    expect(await _indexesOn(db, 'counter_lapses'),
        contains('idx_lapse_counter_ts'));
  });

  test('fresh and migrated databases have identical table SQL', () async {
    // The rebuild runs from both `onCreate` and the v18 `onUpgrade` block;
    // a fresh install and a migrated install must converge on the same
    // schema, or the FKs exist for one population and not the other.
    final fresh = RecoveryDatabase.forTesting(
        NativeDatabase.memory() as QueryExecutor);
    addTearDown(() async {
      await fresh.close();
    });
    await fresh.customStatement('SELECT 1');

    Future<Map<String, String>> tableSql(RecoveryDatabase d) async {
      final rows = await d
          .customSelect(
            "SELECT name, sql FROM sqlite_master WHERE type='table' AND "
            "name IN ('pet_events','counter_lapses','raid_damage_receipts',"
            "'raid_victory_receipts','reward_receipts')",
          )
          .get();
      return {
        for (final r in rows)
          r.read<String>('name'): r.read<String>('sql'),
      };
    }

    expect(await tableSql(db), await tableSql(fresh));
  });

  test('deleting a pet cascades to its events, and only its events',
      () async {
    await db.upsertPet(RecoveryPetRow(
      id: 'other_pet',
      name: 'Ember',
      speciesOrStyle: 'wolf',
      energy: 100,
      bond: 12,
      mood: 'content',
      sparks: 40,
      unlockedItems: '[]',
      equippedOutfit: '[]',
      lastFedAt: 1690000300000,
      createdAt: 1680000000000,
      equippedSlotsJson: '[]',
      pathLevel: 1,
      pathXp: 0,
    ));
    await db.addPetEvent(PetEventRow(
      id: 'pe-3',
      petId: 'other_pet',
      eventType: 'care',
      sparksDelta: 5,
      timestamp: 1690000310000,
    ));
    expect(await countRows('pet_events'), 3);

    await db.customStatement(
        "DELETE FROM recovery_pets WHERE id = 'active_pet'");
    expect(await countRows('pet_events'), 1);
    final remaining =
        await db.customSelect('SELECT id FROM pet_events').getSingle();
    expect(remaining.read<String>('id'), 'pe-3');
  });

  test('deleting a counter cascades to its lapses', () async {
    await db.deleteCounter('c-1');
    expect(await countRows('counter_lapses'), 0);
    expect(await countRows('counters'), 0);
  });

  test('deleting a raid cascades to its damage and victory receipts',
      () async {
    await db.deleteActiveRaid('r-1');
    expect(await countRows('raid_damage_receipts'), 0);
    expect(await countRows('raid_victory_receipts'), 0);
    expect(await countRows('active_raids'), 0);
  });

  test('deleting a recovery action cascades to its receipt', () async {
    await db.customStatement(
        "DELETE FROM recovery_actions WHERE event_id = 'act-1'");
    expect(await countRows('reward_receipts'), 0);
  });

  test('an orphan pet event is rejected instead of stored', () async {
    await expectLater(
      db.addPetEvent(PetEventRow(
        id: 'ghost-1',
        petId: 'ghost-pet',
        eventType: 'care',
        sparksDelta: 0,
        timestamp: 1,
      )),
      throwsA(isA<Exception>()),
    );
    expect(await countRows('pet_events'), 2,
        reason: 'the rejected insert must not leave a partial row');
  });

  test('backup export round-trips and quick_check is ok', () async {
    final backup =
        File('${file.parent.path}${Platform.pathSeparator}backup.db');
    await db.exportDatabaseBackup(backup);
    expect(backup.existsSync(), isTrue);
    expect(backup.lengthSync(), greaterThan(0));
    expect(await db.checkDatabaseIntegrity(), ['ok']);

    final restored = RecoveryDatabase.forTesting(
        NativeDatabase(backup) as QueryExecutor);
    addTearDown(() async {
      await restored.close();
    });
    await restored.customStatement('SELECT 1');
    final n = await restored
        .customSelect('SELECT COUNT(*) AS n FROM pet_events')
        .getSingle();
    expect(n.read<int>('n'), 2);
    expect(await restored.checkDatabaseIntegrity(), ['ok']);
  });

  test('re-opening an already-migrated database is a no-op', () async {
    await db.close();
    final reopened =
        RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    addTearDown(() async {
      await reopened.close();
    });
    await reopened.customStatement('SELECT 1');
    final v = await reopened.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
    expect(await countRowsOf(reopened, 'pet_events'), 2);
  });
});

/// Builds a database that is byte-for-byte v18 with a queued outbox row in
/// it. The caller reopens it with [RecoveryDatabase], which is what triggers
/// the real `onUpgrade(18 -> 19)`.
///
/// This is the one group that proves the v19 block itself runs: the older
/// seeders also traverse it, but only this group seeds a row in the table the
/// v19 column lands on, so only this group can tell a v19 block that silently
/// no-ops from one that adds the column with the right default.
Future<File> seedPopulatedV18() async {
  final dir = await Directory.systemTemp.createTemp('rf_migration_v18_');
  final file = File('${dir.path}${Platform.pathSeparator}recovery.db');
  final seed = RecoveryDatabase.forTesting(
    NativeDatabase(file) as QueryExecutor,
  );
  var seedClosed = false;
  addTearDown(() async {
    if (!seedClosed) {
      try {
        await seed.close();
      } on Object {
        // Already failing; a close error must not mask the real one.
      }
    }
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows can hold a handle briefly; a leaked temp dir is not a test
        // failure and must never turn a green test red.
      }
    }
  });

  // onCreate builds the authoritative v19 schema; strip exactly the v19
  // addition back out, so the seeded database is a real v18 database.
  await seed.customStatement('SELECT 1');
  await seed.customStatement(
    'ALTER TABLE circle_outbox_entries DROP COLUMN attempt_count',
  );

  await seed.customStatement(
    "INSERT INTO circle_outbox_entries (outbox_id, event_type, payload_json, status, created_at_utc_ms) "
    "VALUES ('ob-18', 'postCreate', '{\"body\":\"queued before v19\"}', 'queued', 1700000004000)",
  );

  // The one line that turns a v19 database into a v18 database. Drift reads
  // the version from `PRAGMA user_version`, exactly as it will on a real upgrade.
  await seed.customStatement('PRAGMA user_version = 18');
  seedClosed = true;
  await seed.close();
  return file;
}

group('v18 -> v19 migration on a populated database', () {
  late File file;
  late RecoveryDatabase db;

  setUp(() async {
    file = await seedPopulatedV18();
    db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
    await db.customStatement('SELECT 1');
  });

  tearDown(() async {
    await db.close();
  });

  test('lands on schema version 19', () async {
    final v = await db.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });

  test('attempt_count column exists, backfills 0, and is writable', () async {
    final row = await db
        .customSelect(
          'SELECT attempt_count FROM circle_outbox_entries WHERE outbox_id = "ob-18"',
        )
        .getSingle();
    expect(row.read<int>('attempt_count'), 0);

    // Writable through the Drift companion, not just raw SQL.
    await db
        .into(db.circleOutboxEntries)
        .insert(
          CircleOutboxEntriesCompanion.insert(
            outboxId: 'ob-19',
            eventType: 'postCreate',
            payloadJson: '{}',
            status: 'queued',
            createdAtUtcMs: 2,
            attemptCount: const Value(3),
          ),
        );
    final written = await db.getCircleOutboxEntry('ob-19');
    expect(written!.attemptCount, 3);

    // The pre-existing queued row survives the hop untouched.
    final old = await db.getCircleOutboxEntry('ob-18');
    expect(old!.status, 'queued');
    expect(old.attemptCount, 0);
  });

  test('re-opening an already-migrated database is a no-op', () async {
    await db.close();
    final reopened = RecoveryDatabase.forTesting(
      NativeDatabase(file) as QueryExecutor,
    );
    addTearDown(() async {
      await reopened.close();
    });
    await reopened.customStatement('SELECT 1');
    final v = await reopened.customSelect('PRAGMA user_version').getSingle();
    expect(v.data['user_version'], 19);
  });
});

group('v12 -> v19 migration on a populated database', () {
    late File file;
    late RecoveryDatabase db;
    var dbClosed = false;

    setUp(() async {
      file = await _seedPopulatedV12();
      // This open is what runs onUpgrade. If the migration is wrong, it throws
      // here and every test in the group fails, which is the point.
      db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
      dbClosed = false;
    });

    tearDown(() async {
      if (!dbClosed) await db.close();
      final dir = file.parent;
      if (dir.existsSync()) {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // See note in _seedPopulatedV12.
        }
      }
    });

    /// Raw scalar SELECT. Several of these tables have no read helper at all
    /// (`getAllCounters` is a Stream, and there is no `getJournalEntry`), and
    /// going through SQL here also means the test does not depend on a
    /// convenience method it is meant to be validating.
    Future<int> countRows(String table) async {
      final r = await db
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      return r.read<int>('n');
    }

    test('lands on schema version 19', () async {
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.data['user_version'], 19);
      expect(db.schemaVersion, 19);
    });

    test('v15-v17 tables exist and are writable afterwards', () async {
      expect(await countRows('circle_outbox_entries'), 0);
      expect(await countRows('recovery_actions'), 0);
      expect(await countRows('reward_receipts'), 0);
      expect(await countRows('raid_damage_receipts'), 0);
      expect(await countRows('raid_victory_receipts'), 0);
      expect(await countRows('craving_logs'), 0);
      expect(await countRows('counter_lapses'), 0);
      expect(await countRows('encrypted_worksheets'), 0);
      expect(await countRows('metaprogression_states'), 0);
      // v17 objects: only the v16 -> v17 group asserted these before, so a
      // v17 block that silently no-ops for `from < 16` upgrades would have
      // passed this group. They are pinned here too.
      expect(await countRows('sync_outbox_entries'), 0);
      expect(await countRows('support_tickets'), 0);
      expect(await _indexesOn(db, 'sync_outbox_entries'),
          contains('idx_sync_outbox_owner_seq'));

      final journalCols = await db
          .customSelect("SELECT name FROM pragma_table_info('journal_entries')")
          .get();
      final journalNames =
          journalCols.map((r) => r.read<String>('name')).toSet();
      expect(journalNames, contains('labels_encrypted'),
          reason: 'the v17 block adds labels_encrypted to journal_entries');
      final journalRow = await db
          .customSelect(
            'SELECT labels_encrypted FROM journal_entries WHERE id = "j-1"',
          )
          .getSingle();
      expect(journalRow.data['labels_encrypted'], isNull,
          reason: 'a pre-v17 journal row has no labels; the column must '
              'backfill NULL, not an empty string');

      await db.into(db.supportTickets).insert(SupportTicketsCompanion.insert(
            id: 't-1',
            category: 'safety',
            status: 'faq',
            createdAtMs: 1,
            updatedAtMs: 1,
          ));
      await db.into(db.syncOutboxEntries).insert(
          SyncOutboxEntriesCompanion.insert(
            id: 'o-1',
            ownerKeyHash: 'owner-1',
            entityType: 'counter',
            entityId: 'c-1',
            deltaEncrypted: 'ENC2_test',
            sequence: 1,
            createdAtMs: 1,
          ));
      expect((await db.select(db.supportTickets).get()).single.id, 't-1');
      expect((await db.select(db.syncOutboxEntries).get()).single.id, 'o-1');

      await db.addCravingLog(CravingLogRow(
        id: 'mig_crave_1',
        createdAtUtcMs: 1700000000000,
        substance: 'Alcohol',
        intensityBefore: 7,
        intensityAfter: 3,
        haltFlagsJson: '["Tired"]',
        copingTool: 'Urge Surfing',
        surfSeconds: 180,
        noteEncrypted: 'ENC2_test',
      ));
      expect(await countRows('craving_logs'), 1);
    });

    test('keeps every pre-existing row — no data loss', () async {
      final syncs = await db.getAllFellowshipSyncs();
      expect(syncs, hasLength(2),
          reason: 'a migration that dropped fellowship_syncs rows would let a '
              'user bank the 24h reward repeatedly');

      expect(await countRows('profiles'), 1,
          reason: 'profiles is unrelated to v13 and must be untouched');
      expect(await countRows('journal_entries'), 1,
          reason: 'journal entries are the irreplaceable data in this app');
      expect(await countRows('counters'), 1);
      expect(await countRows('constellation_points'), 0);
    });

    test('journal ciphertext is byte-identical after migrating', () async {
      // A migration that "helpfully" rewrote, re-encoded or truncated the
      // encrypted payload would make the entry undecryptable while still
      // looking present. Assert the exact stored value.
      final row = await db
          .customSelect(
            'SELECT content_encrypted FROM journal_entries WHERE id = ?',
            variables: [Variable<String>('j-1')],
          )
          .getSingle();
      expect(row.read<String>('content_encrypted'),
          'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED');
    });

    test('pre-attestation rows read back as unattested, not as garbage',
        () async {
      final syncs = await db.getAllFellowshipSyncs();
      for (final s in syncs) {
        expect(s.peerKeyB64, isNull,
            reason: 'a pre-protocol row has no key; SQLite must backfill NULL, '
                'not the empty string, or the key cooldown will match on ""');
        expect(s.attested, 0,
            reason: 'attested is declared with a default of 0 precisely so '
                'these rows stay readable instead of failing NOT NULL');
        expect(s.role, isNull);
      }
      // And the original values are still intact alongside the new ones.
      expect(syncs.first.peerAlias, 'BrightOak');
      expect(syncs.first.xpAwarded, 50);
    });

    test('adds the v13 columns', () async {
      final cols = await db
          .customSelect("SELECT name FROM pragma_table_info('fellowship_syncs')")
          .get();
      final names = cols.map((r) => r.read<String>('name')).toSet();
      expect(names, containsAll(<String>{
        'peer_key_b64',
        'attested',
        'role',
      }));
    });

    test('adds the (peer_key_b64, timestamp) index', () async {
      expect(await _indexesOn(db, 'fellowship_syncs'),
          contains('idx_sync_key_ts'));
    });

    test('does NOT drop the v12 (peer_alias, timestamp) index', () async {
      // The alias lookup is deliberately RETAINED alongside the key lookup so a
      // user who synced under the old protocol still cannot bank a second
      // grant. If this index were dropped the query would still work but scan
      // the table — and a migration that removes a v12 index is a regression
      // hiding behind a passing test.
      expect(await _indexesOn(db, 'fellowship_syncs'),
          contains('idx_sync_peer_ts'));
    });

    test('a migrated row can carry a peer key, and the key cooldown finds it',
        () async {
      // The new column existing is not enough — it has to be USABLE, or the
      // cooldown silently stops applying to everyone.
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.addFellowshipSync(FellowshipSync(
        id: 'new-1',
        peerAlias: 'BrightOak',
        timestamp: now,
        xpAwarded: 50,
        peerKeyB64: 'PEER-PUBLIC-KEY-B64',
        attested: 1,
        role: 'inviter',
      ));

      final byKey = await db.getRecentFellowshipSyncsForPeerKey(
          'PEER-PUBLIC-KEY-B64', now - 60000);
      expect(byKey.map((r) => r.id), contains('new-1'));
      expect(byKey.single.attested, 1);
      expect(byKey.single.role, 'inviter');
    });

    test('the key cooldown does NOT match keyless legacy rows', () async {
      // By design: legacy rows have no key, so they are invisible here. That is
      // exactly WHY the alias lookup is still called alongside it — asserted in
      // the next test. If this ever starts matching, someone has "fixed" it by
      // treating NULL as a key.
      final byKey = await db.getRecentFellowshipSyncsForPeerKey(
          'PEER-PUBLIC-KEY-B64', 0);
      expect(byKey, isEmpty);
    });

    test('the retained ALIAS cooldown still blocks a pre-protocol peer',
        () async {
      // This is the anti-double-banking property. If migrating a v12 database
      // broke the legacy alias lookup, a user who synced yesterday could bank a
      // second +50 XP today and the cooldown would be gone.
      final byAlias = await db.getRecentFellowshipSyncsForPeer('BrightOak', 0);
      expect(byAlias.map((r) => r.id), contains('old-1'));
    });

    test('re-opening an already-migrated database is a no-op', () async {
      await db.close();
      dbClosed = true;
      // Drift must not re-run onUpgrade: `createIndex`/`addColumn` would throw
      // or duplicate on a second pass. Real installs reopen the database on
      // every single cold start, so an unstable migration would be fatal.
      final reopened = RecoveryDatabase.forTesting(
          NativeDatabase(file) as QueryExecutor);
      addTearDown(() async {
        try {
          await reopened.close();
        } on Object {
          // Best effort; the assertion below is what matters.
        }
      });
      expect(await reopened.getAllFellowshipSyncs(), hasLength(2));
      final v = await reopened.customSelect('PRAGMA user_version').getSingle();
      expect(v.data['user_version'], 19);
    });
  });

  // ---------------------------------------------------------------------------
  // The v12 group above is the path almost every current install takes. This
  // group is the OTHER end of it: a v1 database, which is a first-release
  // install, upgraded all the way to v19 in one launch.
  //
  // Why this matters even though v12 is more common: `onUpgrade` is ONE function
  // containing EIGHTEEN `if (from < N)` blocks. The v12 test proves the last one.
  // A defect in any of the other seventeen — a wrong column name, a table that is
  // created in the wrong order relative to something that reads it, a
  // non-nullable column added without a default onto a table that already has
  // rows — is invisible to every other test in this repo, because every other
  // test creates a fresh database and only ever runs `onCreate`.
  //
  // The users on v1 are also exactly the users most likely to hit it: they have
  // upgraded the most times, so they traverse the most blocks.
  // ---------------------------------------------------------------------------
  group('v1 -> v19 migration on a populated database (all eighteen blocks)',
      () {
    late File file;
    late RecoveryDatabase db;
    var dbClosed = false;

    setUp(() async {
      file = await _seedPopulatedV1();
      db = RecoveryDatabase.forTesting(NativeDatabase(file) as QueryExecutor);
      dbClosed = false;
    });

    tearDown(() async {
      if (!dbClosed) await db.close();
      final dir = file.parent;
      if (dir.existsSync()) {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // See note in _seedPopulatedV1.
        }
      }
    });

    Future<int> countRows(String table) async {
      final r = await db
          .customSelect('SELECT COUNT(*) AS n FROM $table')
          .getSingle();
      return r.read<int>('n');
    }

    Future<List<Map<String, Object?>>> rowsOf(String table) async {
      final rs = await db.customSelect('SELECT * FROM $table').get();
      return rs.map((r) => r.data).toList();
    }

    test('runs every block and lands on schema version 19', () async {
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.data['user_version'], 19,
          reason: 'a v1 install must traverse all eighteen `if (from < N)` blocks');
    });

    test('the four tables that existed at v1 survive with their rows', () async {
      expect(await countRows('profiles'), 1);
      expect(await countRows('journal_entries'), 1);
      expect(await countRows('counters'), 1);
      expect(await countRows('constellation_points'), 1);
    });

    test('the v1 NOT NULL text columns are still readable afterwards', () async {
      // These have no default, so an `addColumn` on them would either fail the
      // migration outright or invent a value. A user with a saved goal list must
      // still have it.
      final profile = (await rowsOf('profiles')).single;
      expect(profile['selected_goals'], '["quit"]');
      expect(profile['active_paths'], '["aa"]');
    });

    test('journal ciphertext is byte-identical after eighteen migrations',
        () async {
      final entry = (await rowsOf('journal_entries')).single;
      expect(entry['content_encrypted'], 'CIPHER-TEXT-THAT-MUST-NOT-BE-TOUCHED');
      expect(entry['mood_rating'], 3);
      expect(entry['timestamp'], 1690000001000);
    });

    test('every table the migration creates exists afterwards', () async {
      // created by v2, v3, v5 (x2), v7, v10, v11, v14 (x4), v15, v16 (x4), v17 (x2)
      for (final t in const [
        'weekly_goals',
        'wellness_check_ins',
        'recovery_pets',
        'pet_events',
        'feed_posts',
        'fellowship_syncs',
        'active_raids',
        'recovery_actions',
        'reward_receipts',
        'raid_damage_receipts',
        'raid_victory_receipts',
        'circle_outbox_entries',
        'craving_logs',
        'counter_lapses',
        'encrypted_worksheets',
        'metaprogression_states',
        'sync_outbox_entries',
        'support_tickets',
      ]) {
        expect(await countRows(t), 0,
            reason: '$t did not exist at v1; the migration must create it');
      }
    });

    test('every index is created — v12\'s seven, v13\'s one, v15/v16/v17\'s four',
        () async {
      // The v12 block is the one that adds indexes; reaching it from v1 means
      // also creating fellowship_syncs first (v10). If a block were reordered or
      // an index referenced a table that did not exist yet, this is where it
      // would fail. The v15, v16 and v17 blocks add one index each
      // (idx_circle_outbox_status, idx_craving_ts, idx_lapse_counter_ts,
      // idx_sync_outbox_owner_seq); only the v16 group asserted the last one
      // before, so a v17 block that no-ops for `from < 16` would have passed
      // this group.
      for (final i in const [
        'idx_journal_ts',
        'idx_checkin_ts',
        'idx_feed_status_created',
        'idx_feed_flag',
        'idx_pet_events_pet_ts',
        'idx_sync_peer_ts',
        'idx_points_ts',
        'idx_sync_key_ts',
        'idx_circle_outbox_status',
        'idx_craving_ts',
        'idx_lapse_counter_ts',
        'idx_sync_outbox_owner_seq',
      ]) {
        final rows = await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type='index' AND name=?",
              variables: [Variable<String>(i)],
            )
            .get();
        expect(rows, hasLength(1), reason: 'missing index $i');
      }
    });

    test('columns added without a default come back null, not as garbage',
        () async {
      // The exact v3 -> v6 shape: a nullable column added onto a table that
      // already has rows. It must read null. If it read as an empty string or a
      // zero, some caller would treat "has a value" as true and act on it.
      final profile = (await rowsOf('profiles')).single;
      expect(profile.containsKey('selected_values'), isTrue);
      expect(profile['selected_values'], isNull);
      expect(profile['sponsor_phone'], isNull);
      expect(profile['custom_help_phone'], isNull);
      expect(profile['personality_json'], isNull);

      // The v17 column on a table that existed at v1: a first-release journal
      // row has no labels, so it must read null — the same shape as the
      // profile columns above.
      final entry = (await rowsOf('journal_entries')).single;
      expect(entry.containsKey('labels_encrypted'), isTrue);
      expect(entry['labels_encrypted'], isNull);
    });

    test('the one column added WITH a default is backfilled, not null', () async {
      // SQLite backfills the declared default on ADD COLUMN, which is what makes
      // this safe on a device holding real rows: without it, adding
      // `daily_cost` to a table that already has rows would either fail or leave
      // NULL, and every clean-time calculation would then read null.
      //
      // Only `counters.daily_cost` is genuinely ADDED by a migration block.
      // `journal_entries.is_synced_to_cloud` and
      // `profiles.biometric_lock_enabled` also default, but no `if (from < N)`
      // block adds them — they existed at v1, so their values were written by
      // the INSERT above, not by the migration. They are pinned below only so a
      // future schema edit that changes a default is noticed.
      final counter = (await rowsOf('counters')).single;
      expect(counter['daily_cost'], 0.0,
          reason: 'counters.daily_cost is added at v8 with default 0.0');

      final entry = (await rowsOf('journal_entries')).single;
      expect(entry['is_synced_to_cloud'], 0);

      final profile = (await rowsOf('profiles')).single;
      expect(profile['biometric_lock_enabled'], 0);
    });

    test('the migrated pet table is WRITABLE, not merely present', () async {
      // The end-to-end point of the whole exercise: after eighteen migrations the
      // tables are not just present, they accept what the real code writes.
      // recovery_pets did not exist at v1 (v5 creates it) and gained three
      // columns at v9, so it is the table most exposed to a create-then-alter
      // ordering mistake — and `equipped_slots_json`/`path_level`/`path_xp` are
      // NOT NULL, so an alter that failed to backfill turns every later write
      // into a constraint violation rather than a visible error at migration
      // time.
      final now = 1690000009000;
      await db.upsertPet(RecoveryPetRow(
        id: 'active_pet',
        name: 'Ash',
        speciesOrStyle: 'wolf',
        energy: 100,
        bond: 12,
        mood: 'content',
        sparks: 40,
        unlockedItems: '[]',
        equippedOutfit: '[]',
        lastFedAt: now,
        createdAt: now,
        equippedSlotsJson: '[]',
        pathLevel: 1,
        pathXp: 0,
      ));
      final row = await db.getPet('active_pet');
      expect(row, isNotNull);
      expect(row!.sparks, 40);
      expect(row.pathLevel, 1);
      expect(await countRows('recovery_pets'), 1);
    });

    test('re-opening after the eighteen-block migration is a no-op', () async {
      await db.close();
      dbClosed = true;
      final reopened = RecoveryDatabase.forTesting(
          NativeDatabase(file) as QueryExecutor);
      addTearDown(() async {
        try {
          await reopened.close();
        } on Object {
          // Best effort; the assertion below is what matters.
        }
      });
      final v = await reopened.customSelect('PRAGMA user_version').getSingle();
      expect(v.data['user_version'], 19);
      expect(await countRowsOf(reopened, 'profiles'), 1);
    });
  });
}

/// `countRows` needs a database handle, and the reopen test holds a second one.
Future<int> countRowsOf(RecoveryDatabase db, String table) async {
  final r =
      await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle();
  return r.read<int>('n');
}