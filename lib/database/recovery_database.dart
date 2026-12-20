// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';

part 'recovery_database.g.dart';

@DataClassName('Profile')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get anonymousUsername => text().nullable()();
  IntColumn get createdAt => integer()();
  BoolColumn get biometricLockEnabled => boolean().withDefault(const Constant(false))();
  TextColumn get selectedGoals => text()();
  TextColumn get activePaths => text()();
  TextColumn get selectedValues => text().nullable()();
  TextColumn get sponsorPhone => text().nullable()();
  TextColumn get customHelpPhone => text().nullable()();
  TextColumn get personalityJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('Counter')
class Counters extends Table {
  TextColumn get id => text()();
  TextColumn get label => text()();
  IntColumn get startDateTime => integer()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  RealColumn get dailyCost => real().withDefault(const Constant(0.0))();

  @override
  Set<Column> get primaryKey => {id};
}

// v12: every watched query on these tables filters and/or orders by the indexed
// columns. Without them each emission was a full scan plus a sort.
@TableIndex(name: 'idx_journal_ts', columns: {#timestamp})
@DataClassName('JournalEntry')
class JournalEntries extends Table {
  TextColumn get id => text()();
  IntColumn get timestamp => integer()();
  IntColumn get moodRating => integer()();
  TextColumn get contentEncrypted => text()();
  BoolColumn get isSyncedToCloud => boolean().withDefault(const Constant(false))();
  // RP-05a: optional AES-GCM ciphertext of a label id list. Never plaintext —
  // a label such as "trauma" must not be visible in the database file.
  TextColumn get labelsEncrypted => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_points_ts', columns: {#timestamp})
@DataClassName('ConstellationPoint')
class ConstellationPoints extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get category => text()();
  IntColumn get timestamp => integer()();
  RealColumn get positionX => real()();
  RealColumn get positionY => real()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WeeklyGoal')
class WeeklyGoals extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get targetCount => integer()();
  IntColumn get currentCount => integer().withDefault(const Constant(0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_checkin_ts', columns: {#timestamp})
@DataClassName('WellnessCheckIn')
class WellnessCheckIns extends Table {
  TextColumn get id => text()();
  IntColumn get timestamp => integer()();
  RealColumn get spiritual => real()();
  RealColumn get intellectual => real()();
  RealColumn get emotional => real()();
  RealColumn get physical => real()();
  RealColumn get social => real()();
  RealColumn get occupational => real()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Community "Recovery Circle" feed (Volume III /community_feeds).
/// Privacy posture: alias-only, no location fields, no sober-time numbers.
@TableIndex(name: 'idx_feed_status_created', columns: {#status, #createdAt})
@TableIndex(name: 'idx_feed_flag', columns: {#flagCount})
@DataClassName('FeedPost')
class FeedPosts extends Table {
  TextColumn get id => text()();
  TextColumn get authorAlias => text()();

  /// story | chip | shape
  TextColumn get kind => text()();
  TextColumn get body => text().withLength(min: 1, max: 480)();

  /// Optional constellation share payload (relative star positions).
  TextColumn get shapeJson => text().nullable()();

  /// true when relapse-language was detected — post publishes but renders a
  /// persistent support-resources footer (rule C4).
  BoolColumn get needsSupport => boolean().withDefault(const Constant(false))();

  /// visible | pending | hidden
  TextColumn get status => text().withDefault(const Constant('visible'))();
  IntColumn get flagCount => integer().withDefault(const Constant(0))();

  /// Masked support reaction counts (Volume III support_reactions).
  IntColumn get strengthCount => integer().withDefault(const Constant(0))();
  IntColumn get proudCount => integer().withDefault(const Constant(0))();
  IntColumn get respectCount => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  BoolColumn get isMine => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RecoveryPetRow')
class RecoveryPets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get speciesOrStyle => text().withDefault(const Constant('kin'))();
  RealColumn get energy => real().withDefault(const Constant(0.7))();
  RealColumn get bond => real().withDefault(const Constant(0.2))();
  TextColumn get mood => text().withDefault(const Constant('hopeful'))();
  IntColumn get sparks => integer().withDefault(const Constant(10))();
  TextColumn get unlockedItems => text().withDefault(const Constant('["starter_glow"]'))();
  TextColumn get equippedOutfit => text().withDefault(const Constant('starter_glow'))();
  IntColumn get lastFedAt => integer()();
  IntColumn get createdAt => integer()();
  // R28: migrated pet state — equippedSlots JSON, path progression
  TextColumn get equippedSlotsJson => text().withDefault(const Constant('{}'))();
  IntColumn get pathLevel => integer().withDefault(const Constant(1))();
  IntColumn get pathXp => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_pet_events_pet_ts', columns: {#petId, #timestamp})
@DataClassName('PetEventRow')
class PetEvents extends Table {
  TextColumn get id => text()();
  TextColumn get petId => text()();
  TextColumn get eventType => text()();
  IntColumn get sparksDelta => integer().withDefault(const Constant(0))();
  IntColumn get timestamp => integer()();
  TextColumn get metaJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_sync_peer_ts', columns: {#peerAlias, #timestamp})
@TableIndex(name: 'idx_sync_key_ts', columns: {#peerKeyB64, #timestamp})
@DataClassName('FellowshipSync')
class FellowshipSyncs extends Table {
  TextColumn get id => text()();
  TextColumn get peerAlias => text()();
  IntColumn get timestamp => integer()();
  IntColumn get xpAwarded => integer()();

  /// The peer's Ed25519 PUBLIC key, base64. Nullable because rows written
  /// before the attestation protocol have none.
  ///
  /// This is the field that makes the 24-hour cooldown meaningful. The old
  /// cooldown was keyed on `peerAlias`, which is a string the PEER CHOOSES —
  /// so "BrightOak" became "BrightOak2" defeated the 24-hour limit
  /// completely. A public key cannot be renamed without regenerating the
  /// install's identity, so the limit now applies to who you are, not to what
  /// you typed.
  TextColumn get peerKeyB64 => text().nullable()();

  /// 1 when BOTH sides signed a nonce pair for this handshake, 0 otherwise.
  ///
  /// Int rather than bool because Drift stores bools as int and a migration
  /// default is clearer as `0`. Read it as `sync.attested == 1`.
  IntColumn get attested =>
      integer().withDefault(const Constant(0))();

  /// Which side of the exchange this device was on for this row:
  /// 'inviter' | 'invitee'. Null for pre-attestation rows.
  TextColumn get role => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ActiveRaid')
class ActiveRaids extends Table {
  TextColumn get id => text()();
  TextColumn get bossName => text()();
  IntColumn get maxHp => integer()();
  IntColumn get currentHp => integer()();
  IntColumn get endTime => integer()();
  IntColumn get userContribution => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RecoveryActionRow')
class RecoveryActions extends Table {
  TextColumn get eventId => text()();
  TextColumn get actionType => text()();
  IntColumn get createdAtUtcMs => integer()();
  TextColumn get origin => text()();
  TextColumn get proofTier => text()();
  BoolColumn get synthetic => boolean().withDefault(const Constant(false))();
  TextColumn get redactedMetaJson => text().nullable()();
  IntColumn get schemaVersion => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {eventId};
}

@DataClassName('RewardReceiptRow')
class RewardReceipts extends Table {
  TextColumn get eventId => text()();
  IntColumn get xp => integer()();
  IntColumn get sparks => integer()();
  TextColumn get status => text()();
  IntColumn get policyVersion => integer().withDefault(const Constant(1))();
  IntColumn get awardedAt => integer()();

  @override
  Set<Column> get primaryKey => {eventId};
}

@DataClassName('RaidDamageReceiptRow')
class RaidDamageReceipts extends Table {
  TextColumn get raidId => text()();
  TextColumn get eventId => text()();
  IntColumn get damage => integer()();
  IntColumn get appliedAt => integer()();

  @override
  Set<Column> get primaryKey => {raidId, eventId};
}

@DataClassName('RaidVictoryReceiptRow')
class RaidVictoryReceipts extends Table {
  TextColumn get raidId => text()();
  IntColumn get victoryXp => integer()();
  IntColumn get awardedAt => integer()();

  @override
  Set<Column> get primaryKey => {raidId};
}

@TableIndex(name: 'idx_circle_outbox_status', columns: {#status, #createdAtUtcMs})
@DataClassName('CircleOutboxEntry')
class CircleOutboxEntries extends Table {
  TextColumn get outboxId => text()();
  TextColumn get eventType => text()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text()();
  IntColumn get createdAtUtcMs => integer()();
  IntColumn get lastAttemptUtcMs => integer().nullable()();
  TextColumn get errorMessage => text().nullable()();
  // v19 (P23/x-m9): replay attempt counter. Backs the CircleOutboxStatus.failed
  // retry cap — a permanently failing item stops retrying after maxAttempts
  // instead of retrying unboundedly on every replay. Default 0 so populated
  // databases backfill without data loss.
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {outboxId};
}

@TableIndex(name: 'idx_craving_ts', columns: {#createdAtUtcMs})
@DataClassName('CravingLogRow')
class CravingLogs extends Table {
  TextColumn get id => text()();
  IntColumn get createdAtUtcMs => integer()();
  TextColumn get substance => text().withDefault(const Constant('General'))();
  IntColumn get intensityBefore => integer()();
  IntColumn get intensityAfter => integer().nullable()();
  TextColumn get haltFlagsJson => text().withDefault(const Constant('[]'))();
  TextColumn get copingTool => text().withDefault(const Constant('urge_surf'))();
  IntColumn get surfSeconds => integer().withDefault(const Constant(0))();
  TextColumn get noteEncrypted => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_lapse_counter_ts', columns: {#counterId, #lapseMs})
@DataClassName('CounterLapseRow')
class CounterLapses extends Table {
  TextColumn get id => text()();
  TextColumn get counterId => text()();
  TextColumn get label => text()();
  IntColumn get priorStartMs => integer()();
  IntColumn get lapseMs => integer()();
  IntColumn get priorDays => integer()();
  TextColumn get haltFlagsJson => text().withDefault(const Constant('[]'))();
  TextColumn get noteEncrypted => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('EncryptedWorksheetRow')
class EncryptedWorksheets extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAtMs => integer()();
  TextColumn get payloadEncrypted => text().withDefault(const Constant(''))();
  TextColumn get signOffJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MetaprogressionStateRow')
class MetaprogressionStates extends Table {
  TextColumn get id => text()();
  TextColumn get unlockedRelicsJson => text().withDefault(const Constant('[]'))();
  TextColumn get activeLoadoutJson => text().withDefault(const Constant('[]'))();
  TextColumn get questStatesJson => text().withDefault(const Constant('{}'))();
  TextColumn get weeklyArcJson => text().withDefault(const Constant('{}'))();
  TextColumn get statsJson => text().withDefault(const Constant('{}'))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

// RP-04: local encrypted delta outbox. `ownerKeyHash` is a server-issued,
// non-caller-chosen identifier; the peer-chosen alias is never an ownership key
// (see invariant 11). Rows stay in the single SQLCipher connection and are never
// exported as plaintext. Cloud writes remain fail-closed until the Circle trust
// gates and Firestore path-binding are verified.
@TableIndex(name: 'idx_sync_outbox_owner_seq', columns: {#ownerKeyHash, #sequence})
@DataClassName('SyncOutboxEntry')
class SyncOutboxEntries extends Table {
  TextColumn get id => text()();
  TextColumn get ownerKeyHash => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get deltaEncrypted => text()();
  IntColumn get sequence => integer()();
  IntColumn get createdAtMs => integer()();
  BoolColumn get synced => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

// RP-05b: local-only support ticket FSM. No remote `status` column and no
// Invariant-11 path binding — C5 forbids remote status writes until a moderator
// claim exists, so this table is deliberately device-local.
@DataClassName('SupportTicket')
class SupportTickets extends Table {
  TextColumn get id => text()();
  TextColumn get category => text()();
  TextColumn get status => text()();
  TextColumn get noteEncrypted => text().withDefault(const Constant(''))();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  IntColumn get reopenCount => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [
  Profiles,
  Counters,
  JournalEntries,
  ConstellationPoints,
  WeeklyGoals,
  WellnessCheckIns,
  RecoveryPets,
  PetEvents,
  FeedPosts,
  FellowshipSyncs,
  ActiveRaids,
  RecoveryActions,
  RewardReceipts,
  RaidDamageReceipts,
  RaidVictoryReceipts,
  CircleOutboxEntries,
  CravingLogs,
  CounterLapses,
  EncryptedWorksheets,
  MetaprogressionStates,
  SyncOutboxEntries,
  SupportTickets,
])
class RecoveryDatabase extends _$RecoveryDatabase {
  RecoveryDatabase() : super(_openEncryptedConnection());

  RecoveryDatabase.openEncrypted({
    required File file,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
    bool enforceSqlCipher = false,
  }) : super(openEncryptedDatabaseConnection(
          file: file,
          storage: storage,
          enforceSqlCipher: enforceSqlCipher,
        ));

  RecoveryDatabase.forTesting(super.e);

  static const List<int> kSqlitePlaintextHeader = [
    0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66, // 'SQLite f'
    0x6f, 0x72, 0x6d, 0x61, 0x74, 0x20, 0x33, 0x00, // 'ormat 3\0'
  ];

  /// Returns true if the file begins with the standard plaintext SQLite header.
  /// An encrypted SQLCipher database file will NEVER begin with this header.
  static bool hasPlaintextSqliteHeader(File file) {
    if (!file.existsSync() || file.lengthSync() < 16) return false;
    final bytes = file.openSync().readSync(16);
    if (bytes.length < 16) return false;
    for (var i = 0; i < 16; i++) {
      if (bytes[i] != kSqlitePlaintextHeader[i]) return false;
    }
    return true;
  }

  /// Returns true if an active SQLite connection supports SQLCipher encryption.
  static DynamicLibrary? resolveLinuxSqlCipher() {
    if (!Platform.isLinux) return null;
    for (final name in [
      'libsqlcipher.so',
      'libsqlcipher.so.1',
      'libsqlcipher.so.0',
      '/usr/lib/x86_64-linux-gnu/libsqlcipher.so',
      '/usr/lib/x86_64-linux-gnu/libsqlcipher.so.1',
      '/usr/lib/x86_64-linux-gnu/libsqlcipher.so.0',
    ]) {
      try {
        return DynamicLibrary.open(name);
      } catch (_) {}
    }
    return null;
  }

  static bool isSqlCipherActive() {
    try {
      if (Platform.isLinux) {
        final lib = resolveLinuxSqlCipher();
        if (lib != null) {
          open.overrideFor(OperatingSystem.linux, () => lib);
        }
      }
      final db = sqlite3.openInMemory();
      final rows = db.select('PRAGMA cipher_version');
      db.dispose();
      return rows.isNotEmpty &&
          rows.first.values.isNotEmpty &&
          rows.first.values.first != null &&
          rows.first.values.first.toString().trim().isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  int get schemaVersion => 19;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          // v18: fresh installs must get the foreign keys too — `createAll`
          // builds the tables from the Drift definitions, which deliberately
          // do not declare them (see _applyV18ForeignKeys). Without this,
          // a fresh install would silently lack the constraints a migrated
          // install has.
          await _applyV18ForeignKeys(m);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await customStatement('PRAGMA foreign_keys = OFF');
          await transaction(() async {
            if (from < 2) {
              await _addColumnIfMissing(m, profiles, profiles.selectedValues);
              await m.createTable(weeklyGoals);
            }
            if (from < 3) {
              await m.createTable(wellnessCheckIns);
            }
            if (from < 4) {
              await _addColumnIfMissing(m, profiles, profiles.sponsorPhone);
              await _addColumnIfMissing(m, profiles, profiles.customHelpPhone);
            }
            if (from < 5) {
              await m.createTable(recoveryPets);
              await m.createTable(petEvents);
            }
            if (from < 6) {
              await _addColumnIfMissing(
                  m, profiles, profiles.personalityJson);
            }
            if (from < 7) {
              await m.createTable(feedPosts);
            }
            if (from < 8) {
              await _addColumnIfMissing(m, counters, counters.dailyCost);
            }
            if (from < 9) {
              await _addColumnIfMissing(
                  m, recoveryPets, recoveryPets.equippedSlotsJson);
              await _addColumnIfMissing(
                  m, recoveryPets, recoveryPets.pathLevel);
              await _addColumnIfMissing(
                  m, recoveryPets, recoveryPets.pathXp);
            }
            if (from < 10) {
              await m.createTable(fellowshipSyncs);
            }
            if (from < 11) {
              await m.createTable(activeRaids);
            }
            // v12: indexes. The schema shipped with none, so every watched
            // query that filtered or ordered on a column did a full scan plus
            // a sort on tables that only grow. createIndex is idempotent in
            // Drift, so this is safe to re-run.
            if (from < 12) {
              await m.createIndex(idxJournalTs);
              await m.createIndex(idxCheckinTs);
              await m.createIndex(idxFeedStatusCreated);
              await m.createIndex(idxFeedFlag);
              await m.createIndex(idxPetEventsPetTs);
              await m.createIndex(idxSyncPeerTs);
              await m.createIndex(idxPointsTs);
            }
            // v13: fellowship attestation. `fellowship_syncs` grew the three
            // columns the mutual challenge/response needs — the peer's public
            // key, whether BOTH sides signed, and which side this device was on
            // — plus an index on (peer_key, timestamp).
            //
            // `addColumn` with a default is what makes this safe on a real
            // device: SQLite backfills existing rows with the declared default,
            // so every historical handshake reads as `attested = 0` /
            // `peerKeyB64 = NULL` instead of becoming unreadable. Nullable
            // columns are added without a default and read back as null.
            if (from < 13) {
              await _addColumnIfMissing(
                  m, fellowshipSyncs, fellowshipSyncs.peerKeyB64);
              await _addColumnIfMissing(
                  m, fellowshipSyncs, fellowshipSyncs.attested);
              await _addColumnIfMissing(
                  m, fellowshipSyncs, fellowshipSyncs.role);
              await m.createIndex(idxSyncKeyTs);
            }
            if (from < 14) {
              await m.createTable(recoveryActions);
              await m.createTable(rewardReceipts);
              await m.createTable(raidDamageReceipts);
              await m.createTable(raidVictoryReceipts);
            }
            if (from < 15) {
              await m.createTable(circleOutboxEntries);
              await m.createIndex(idxCircleOutboxStatus);
            }
            if (from < 16) {
              await m.createTable(cravingLogs);
              await m.createTable(counterLapses);
              await m.createTable(encryptedWorksheets);
              await m.createTable(metaprogressionStates);
              await m.createIndex(idxCravingTs);
              await m.createIndex(idxLapseCounterTs);
            }
            // v17: RP-04 encrypted delta outbox + RP-05 local ticket FSM and
            // encrypted journal labels. All columns are nullable or carry a
            // default so populated databases backfill without data loss.
            if (from < 17) {
              await _addColumnIfMissing(
                  m, journalEntries, journalEntries.labelsEncrypted);
              await m.createTable(syncOutboxEntries);
              await m.createTable(supportTickets);
              await m.createIndex(idxSyncOutboxOwnerSeq);
            }
            // v18: foreign keys + backup/integrity primitives. See
            // _applyV18ForeignKeys for why this is a table rebuild, not an
            // ALTER TABLE, and which parent/child pairs are (and are not)
            // constrained. This block does NOT delete any table or column:
            // the RP-05 tables stay exactly as they are — their deletion is
            // decision-gated and rides a separate migration if approved.
            if (from < 18) {
              await _applyV18ForeignKeys(m);
            }
            // v19 (P23/x-m9): replay attempt counter on the circle outbox.
            // Backs the CircleOutboxStatus.failed retry cap. Nullable-safe
            // by construction: the column carries a DEFAULT 0, and
            // _addColumnIfMissing keeps the upgrade idempotent if a
            // partially-migrated database already has it.
            if (from < 19) {
              await _addColumnIfMissing(
                m,
                circleOutboxEntries,
                circleOutboxEntries.attemptCount,
              );
            }
          });
          await customStatement('PRAGMA foreign_keys = ON');
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Adds [column] to [table], unless the table already has that column.
  ///
  /// This is not defensive coding for its own sake; it fixes a live bug.
  ///
  /// `Migrator.createTable` builds a table from its CURRENT drift definition.
  /// So the `if (from < 5)` block that creates `recovery_pets` already produces
  /// a table containing the three columns that `if (from < 9)` then tries to
  /// add. Every install upgrading from v1-v8 therefore hit
  /// `SqliteException: duplicate column name: equipped_slots_json`; the
  /// surrounding transaction rolled back; and the encrypted database would not
  /// open AT ALL — no profile, no journal, nothing readable — until the user
  /// cleared app data, which destroys every one of those rows.
  ///
  /// `fellowship_syncs` had the identical shape (created at v10, three columns
  /// added at v13), so the breakage was not limited to old pets.
  ///
  /// The reason no test caught it: every other test in the repo opens a fresh
  /// database, so only `onCreate` ever ran and `onUpgrade` was never executed
  /// even once. Found by `test/schema_migration_test.dart`, whose v1 group is
  /// the only test that traverses blocks 2 through 12.
  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn<Object> column,
  ) async {
    final existing = await customSelect(
      'PRAGMA table_info(${table.actualTableName})',
    ).get();
    if (existing.any((r) => r.read<String>('name') == column.name)) return;
    await m.addColumn(table, column);
  }

  /// v18: declares the foreign keys the schema never had.
  ///
  /// Track 3 of the 2026-12-04 adversarial audit: zero `references(` anywhere
  /// in `lib/` — `PRAGMA foreign_keys = ON` was enforcing nothing, so a
  /// parent delete left orphan rows behind (manual cleanup existed only for
  /// pets). Five constraints, one per parent/child pair where a parent delete
  /// can orphan rows, all `ON DELETE CASCADE` so deleting a parent cleans up
  /// exactly the rows that were already unreachable without it:
  ///
  ///   pet_events.pet_id            -> recovery_pets(id)
  ///   counter_lapses.counter_id    -> counters(id)
  ///   raid_damage_receipts.raid_id -> active_raids(id)
  ///   raid_victory_receipts.raid_id -> active_raids(id)
  ///   reward_receipts.event_id     -> recovery_actions(event_id)
  ///
  /// `CASCADE`, not `RESTRICT`: `deleteCounter` and `deleteActiveRaid` are
  /// live paths that currently succeed while leaving the children behind, and
  /// `deleteAllPetData` already deletes events before pets by hand. `RESTRICT`
  /// would turn those working deletes into failures.
  ///
  /// Deliberately NOT constrained:
  /// - `raid_damage_receipts.event_id`: it is NOT always a recovery action.
  ///   `RaidService.dealDamageForEvent` is also called directly with
  ///   synthetic event ids (see `test/progression/reward_ledger_test.dart`,
  ///   `'fatal_event_1'` / `'late_event_2'`) that have no `recovery_actions`
  ///   row. An FK there would break that path outright.
  /// - `sync_outbox_entries.entity_id`: polymorphic — `entity_type` decides
  ///   which table it names, so no single parent table exists to reference.
  /// - Everything else has no parent id column at all.
  ///
  /// Why a rebuild, and why not in the Drift table definitions: SQLite cannot
  /// `ALTER TABLE ... ADD FOREIGN KEY` — the only way to add a constraint to
  /// a populated table is the documented 12-step rebuild (new table with the
  /// constraint, copy the rows, drop the old table, rename). And the Drift
  /// definitions are deliberately left untouched: a `.references()` there
  /// would need `recovery_database.g.dart` regenerated by build_runner, which
  /// CI does not run and this VM cannot run, and the generated file must never
  /// be hand-edited — so a definitions-only change would ship a stale
  /// generated file and fresh installs would silently lack the constraints.
  /// The rebuild below is raw SQL, independent of the generated code, and it
  /// runs from BOTH `onCreate` and the `if (from < 18)` block, so a fresh
  /// install and a migrated install converge on identical SQL (pinned by
  /// `test/schema_migration_test.dart`, which compares the two).
  ///
  /// Caller contract: `PRAGMA foreign_keys` must already be OFF when this
  /// runs — `onUpgrade` sets it OFF before its transaction, and `onCreate`
  /// runs on a fresh connection where SQLite defaults it OFF — so the row
  /// copy cannot trip on any orphan the database already holds. Orphans
  /// already on disk SURVIVE the migration: SQLite only enforces FKs on new
  /// writes, it never retroactively validates. They are visible afterwards
  /// via `PRAGMA foreign_key_check`. Deleting user rows in a migration was
  /// not authorised, so this migration declares the constraint and stops.
  /// The column lists below are byte-for-byte the current Drift definitions
  /// (types, NOT NULL, defaults, primary keys) plus the one FK clause each;
  /// the migration test asserts `PRAGMA table_info` is unchanged apart from
  /// the constraint itself.
  Future<void> _applyV18ForeignKeys(Migrator m) async {
    // pet_events.pet_id -> recovery_pets(id). Index is dropped with the old
    // table and recreated below.
    await customStatement('DROP TABLE IF EXISTS pet_events_v18_new');
    await customStatement(
      'CREATE TABLE pet_events_v18_new ('
      'id TEXT NOT NULL, '
      'pet_id TEXT NOT NULL REFERENCES recovery_pets (id) ON DELETE CASCADE, '
      'event_type TEXT NOT NULL, '
      'sparks_delta INTEGER NOT NULL DEFAULT 0, '
      'timestamp INTEGER NOT NULL, '
      'meta_json TEXT, '
      'PRIMARY KEY (id))',
    );
    await customStatement(
      'INSERT INTO pet_events_v18_new '
      '(id, pet_id, event_type, sparks_delta, timestamp, meta_json) '
      'SELECT id, pet_id, event_type, sparks_delta, timestamp, meta_json '
      'FROM pet_events',
    );
    await customStatement('DROP TABLE pet_events');
    await customStatement(
        'ALTER TABLE pet_events_v18_new RENAME TO pet_events');
    await m.createIndex(idxPetEventsPetTs);

    // counter_lapses.counter_id -> counters(id). Index dropped with the old
    // table and recreated below.
    await customStatement('DROP TABLE IF EXISTS counter_lapses_v18_new');
    await customStatement(
      'CREATE TABLE counter_lapses_v18_new ('
      'id TEXT NOT NULL, '
      'counter_id TEXT NOT NULL REFERENCES counters (id) ON DELETE CASCADE, '
      'label TEXT NOT NULL, '
      'prior_start_ms INTEGER NOT NULL, '
      'lapse_ms INTEGER NOT NULL, '
      'prior_days INTEGER NOT NULL, '
      "halt_flags_json TEXT NOT NULL DEFAULT '[]', "
      "note_encrypted TEXT NOT NULL DEFAULT '', "
      'PRIMARY KEY (id))',
    );
    await customStatement(
      'INSERT INTO counter_lapses_v18_new '
      '(id, counter_id, label, prior_start_ms, lapse_ms, prior_days, '
      'halt_flags_json, note_encrypted) '
      'SELECT id, counter_id, label, prior_start_ms, lapse_ms, prior_days, '
      'halt_flags_json, note_encrypted '
      'FROM counter_lapses',
    );
    await customStatement('DROP TABLE counter_lapses');
    await customStatement(
        'ALTER TABLE counter_lapses_v18_new RENAME TO counter_lapses');
    await m.createIndex(idxLapseCounterTs);

    // raid_damage_receipts.raid_id -> active_raids(id). event_id is
    // deliberately NOT a foreign key (see the doc comment above).
    await customStatement(
        'DROP TABLE IF EXISTS raid_damage_receipts_v18_new');
    await customStatement(
      'CREATE TABLE raid_damage_receipts_v18_new ('
      'raid_id TEXT NOT NULL REFERENCES active_raids (id) ON DELETE CASCADE, '
      'event_id TEXT NOT NULL, '
      'damage INTEGER NOT NULL, '
      'applied_at INTEGER NOT NULL, '
      'PRIMARY KEY (raid_id, event_id))',
    );
    await customStatement(
      'INSERT INTO raid_damage_receipts_v18_new '
      '(raid_id, event_id, damage, applied_at) '
      'SELECT raid_id, event_id, damage, applied_at '
      'FROM raid_damage_receipts',
    );
    await customStatement('DROP TABLE raid_damage_receipts');
    await customStatement(
        'ALTER TABLE raid_damage_receipts_v18_new RENAME TO raid_damage_receipts');

    // raid_victory_receipts.raid_id -> active_raids(id).
    await customStatement(
        'DROP TABLE IF EXISTS raid_victory_receipts_v18_new');
    await customStatement(
      'CREATE TABLE raid_victory_receipts_v18_new ('
      'raid_id TEXT NOT NULL REFERENCES active_raids (id) ON DELETE CASCADE, '
      'victory_xp INTEGER NOT NULL, '
      'awarded_at INTEGER NOT NULL, '
      'PRIMARY KEY (raid_id))',
    );
    await customStatement(
      'INSERT INTO raid_victory_receipts_v18_new '
      '(raid_id, victory_xp, awarded_at) '
      'SELECT raid_id, victory_xp, awarded_at '
      'FROM raid_victory_receipts',
    );
    await customStatement('DROP TABLE raid_victory_receipts');
    await customStatement(
        'ALTER TABLE raid_victory_receipts_v18_new RENAME TO raid_victory_receipts');

    // reward_receipts.event_id -> recovery_actions(event_id). Both production
    // writers insert the action row before the receipt in the same
    // transaction, so this cannot trip on a legitimate write.
    await customStatement('DROP TABLE IF EXISTS reward_receipts_v18_new');
    await customStatement(
      'CREATE TABLE reward_receipts_v18_new ('
      'event_id TEXT NOT NULL REFERENCES recovery_actions (event_id) ON DELETE CASCADE, '
      'xp INTEGER NOT NULL, '
      'sparks INTEGER NOT NULL, '
      'status TEXT NOT NULL, '
      'policy_version INTEGER NOT NULL DEFAULT 1, '
      'awarded_at INTEGER NOT NULL, '
      'PRIMARY KEY (event_id))',
    );
    await customStatement(
      'INSERT INTO reward_receipts_v18_new '
      '(event_id, xp, sparks, status, policy_version, awarded_at) '
      'SELECT event_id, xp, sparks, status, policy_version, awarded_at '
      'FROM reward_receipts',
    );
    await customStatement('DROP TABLE reward_receipts');
    await customStatement(
        'ALTER TABLE reward_receipts_v18_new RENAME TO reward_receipts');
  }

  Future<int> saveProfile(Profile profile) =>
      into(profiles).insertOnConflictUpdate(profile);

  Future<Profile?> getProfile(String id) =>
      (select(profiles)..where((tbl) => tbl.id.equals(id))).getSingleOrNull();

  Stream<List<Counter>> watchAllCounters() => select(counters).watch();

  /// One-shot read of every counter. Finalize only needs a point-in-time
  /// answer ("any counters yet?"), so it reads once instead of opening a
  /// watch stream: a stream's disposal schedules a zero-duration timer
  /// that can only fire on a forward fake-time step, which deadlocks
  /// widget tests that await the finalize future (see theme_matrix_test's
  /// unmountScreen note for the same trap).
  Future<List<Counter>> getAllCounters() => select(counters).get();

  Future<int> addCounter(Counter counter) =>
      into(counters).insertOnConflictUpdate(counter);

  Future<void> updateCounterAnniversary(String id, DateTime newDateTime) {
    return (update(counters)..where((tbl) => tbl.id.equals(id))).write(
      CountersCompanion(
        startDateTime: Value(newDateTime.millisecondsSinceEpoch),
      ),
    );
  }

  Future<int> deleteCounter(String id) =>
      (delete(counters)..where((tbl) => tbl.id.equals(id))).go();

  Future<int> addJournalEntry(JournalEntry entry) =>
      into(journalEntries).insert(entry);

  Future<bool> updateJournalEntry(JournalEntry entry) =>
      update(journalEntries).replace(entry);

  Future<List<JournalEntry>> getRecentJournals({int limit = 100}) {
    return (select(journalEntries)
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.timestamp,
                  mode: OrderingMode.desc,
                )
          ])
          ..limit(limit))
        .get();
  }

  Stream<List<JournalEntry>> watchRecentJournals({int limit = 100}) {
    // "Recent" was in the name but there was no LIMIT — the fastest-growing
    // table in the app was fully decoded on every write.
    return (select(journalEntries)
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.timestamp,
                  mode: OrderingMode.desc,
                )
          ])
          ..limit(limit))
        .watch();
  }

  Future<int> addConstellationPoint(ConstellationPoint point) =>
      into(constellationPoints).insertOnConflictUpdate(point);

  Future<List<ConstellationPoint>> getConstellationPoints() =>
      select(constellationPoints).get();

  Stream<List<ConstellationPoint>> watchConstellationPoints() =>
      select(constellationPoints).watch();

  Future<int> addWeeklyGoal(WeeklyGoal goal) =>
      into(weeklyGoals).insertOnConflictUpdate(goal);

  Stream<List<WeeklyGoal>> watchAllWeeklyGoals() => select(weeklyGoals).watch();

  Future<int> incrementWeeklyGoal(String id, {int by = 1}) async {
    // Atomic increment in SQL. Two increments in the same frame both read
    // currentCount = 2 and both wrote 3 — one was lost, and isCompleted was
    // derived from the stale targetCount.
    await customUpdate(
      'UPDATE weekly_goals SET '
      '  current_count = MIN(current_count + ?, 1073741824), '
      '  is_completed = (current_count + ?) >= target_count '
      'WHERE id = ?',
      variables: [
        Variable.withInt(by),
        Variable.withInt(by),
        Variable.withString(id),
      ],
      updates: {weeklyGoals},
    );
    final rows =
        await (select(weeklyGoals)..where((tbl) => tbl.id.equals(id))).get();
    return rows.isEmpty ? 0 : rows.first.currentCount;
  }

  Future<int> resetAllWeeklyGoals() =>
      (update(weeklyGoals)).write(
        WeeklyGoalsCompanion(currentCount: const Value(0), isCompleted: const Value(false)),
      );

  /// Testing helper: delete all pet data (used by integration tests).
  Future<void> deleteAllPetData() async {
    await transaction(() async {
      await delete(petEvents).go();
      await delete(recoveryPets).go();
    });
  }

  Future<int> deleteWeeklyGoal(String id) =>
      (delete(weeklyGoals)..where((tbl) => tbl.id.equals(id))).go();

  Future<int> addWellnessCheckIn(WellnessCheckIn checkIn) =>
      into(wellnessCheckIns).insertOnConflictUpdate(checkIn);

  Future<List<WellnessCheckIn>> getCheckInsForRange(int startMs, int endMs) {
    return (select(wellnessCheckIns)
          ..where((tbl) => tbl.timestamp.isBetweenValues(startMs, endMs))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.timestamp,
                  mode: OrderingMode.desc,
                )
          ]))
        .get();
  }

  Future<RecoveryPetRow?> getPet(String id) =>
      (select(recoveryPets)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> upsertPet(RecoveryPetRow pet) =>
      into(recoveryPets).insertOnConflictUpdate(pet);

  Stream<RecoveryPetRow?> watchPet(String id) {
    return (select(recoveryPets)..where((t) => t.id.equals(id)))
        .watch()
        .map((rows) => rows.isEmpty ? null : rows.first);
  }

  Future<int> addPetEvent(PetEventRow event) => into(petEvents).insert(event);

  // ---- Recovery Circle feed ----

  Future<int> addFeedPost(FeedPost post) async {
    // Existence check + insert in one transaction: two concurrent inserts
    // of the same id used to both read "no existing post" and then race
    // past the check, so one overwrote (or duplicated) the other.
    return transaction(() async {
      final existing = await getFeedPost(post.id);
      if (existing != null) {
        if (existing.authorAlias != post.authorAlias || existing.body != post.body) {
          throw StateError(
            'Post collision detected: existing post ${post.id} cannot be overwritten by a different post.',
          );
        }
        return 0; // Idempotent retry of identical post
      }
      return into(feedPosts).insert(post);
    });
  }

  /// Single post read, for moderation paths and tests.
  Future<FeedPost?> getFeedPost(String id) =>
      (select(feedPosts)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Rule C3: newest first. There is deliberately no sober-time field to
  /// sort by — the feed cannot become a leaderboard.
  Stream<List<FeedPost>> watchVisibleFeed() {
    return (select(feedPosts)
          ..where((t) => t.status.equals('visible'))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.desc,
                )
          ]))
        .watch();
  }

  /// Rule C5: moderation queue = pending + community-flagged posts.
  Stream<List<FeedPost>> watchModerationQueue() {
    return (select(feedPosts)
          ..where((t) =>
              t.status.equals('pending') | t.flagCount.isBiggerThanValue(0))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.desc,
                )
          ]))
        .watch();
  }

  Future<void> reactToPost(String postId,
      {required String kind, int by = 1}) async {
    // Throw on an unknown kind instead of silently doing nothing. The two
    // halves used to disagree: the `switch` read respectCount for anything
    // unmatched, but the Companion used strict equality and so wrote three
    // `Value.absent()` columns — an UPDATE that changed nothing, with the
    // reaction evaporating and no error. A bad `kind` also reached Firestore as
    // '${kind}Count', desyncing local and cloud.
    final column = switch (kind) {
      'strength' => feedPosts.strengthCount,
      'proud' => feedPosts.proudCount,
      'respect' => feedPosts.respectCount,
      _ => throw ArgumentError.value(
          kind, 'kind', 'must be one of strength, proud, respect'),
    };
    // One SQL statement: `SET <col> = <col> + ?`. A Dart read-modify-write
    // lost concurrent reactions.
    await customUpdate(
      'UPDATE feed_posts SET ${column.name} = MIN(${column.name} + ?, 1073741824) WHERE id = ?',
      variables: [Variable.withInt(by), Variable.withString(postId)],
      updates: {feedPosts},
    );
  }

  Future<int> flagPost(String id) {
    // Increment, not assign. `flagCount: Value(1)` reset a post that 7 users
    // had reported back down to 1, destroying the moderation signal that rule
    // C5 depends on.
    return customUpdate(
      "UPDATE feed_posts SET flag_count = MIN(flag_count + 1, 1073741824), status = 'pending' WHERE id = ?",
      variables: [Variable.withString(id)],
      updates: {feedPosts},
    );
  }

  Future<int> setPostStatus(String id, String status) {
    return (update(feedPosts)..where((tbl) => tbl.id.equals(id)))
        .write(FeedPostsCompanion(status: Value(status)));
  }

  Future<int> deleteFeedPost(String id) =>
      (delete(feedPosts)..where((tbl) => tbl.id.equals(id))).go();

  /// Targeted UPDATE for a single profile column. `saveProfile` replaces every
  /// column from a snapshot the caller read earlier, so the settings screen
  /// toggling one boolean could revert a concurrent write (onboarding finishing
  /// `selectedGoals`, or the SOS service persisting `sponsorPhone`).
  Future<int> setProfileBiometricLock(String id, bool enabled) =>
      (update(profiles)..where((tbl) => tbl.id.equals(id))).write(
        ProfilesCompanion(biometricLockEnabled: Value(enabled)),
      );

  /// Targeted UPDATE for the SOS contact columns (P20). The Drift
  /// `profiles` copy is the canonical sponsor/custom-help phone: the
  /// settings screen writes here on every SOS save (and reads it first on
  /// load), with the secure-storage copy as the fallback. Targeted, like
  /// [setProfileBiometricLock], so saving SOS contacts cannot revert a
  /// concurrent profile write the way a whole-row [saveProfile] would.
  Future<int> setProfileSosPhones(
    String id, {
    String? sponsorPhone,
    String? customHelpPhone,
  }) {
    if (sponsorPhone == null && customHelpPhone == null) return Future.value(0);
    return (update(profiles)..where((tbl) => tbl.id.equals(id))).write(
      ProfilesCompanion(
        sponsorPhone:
            sponsorPhone == null ? const Value.absent() : Value(sponsorPhone),
        customHelpPhone: customHelpPhone == null
            ? const Value.absent()
            : Value(customHelpPhone),
      ),
    );
  }

  Stream<List<PetEventRow>> watchPetEvents(String petId, {int limit = 50}) {
    // LIMIT in SQL, not `.take(50)` in Dart. Callers were decoding the entire
    // ledger on every single write and throwing most of it away — and the table
    // is never pruned, so that cost grew without bound.
    return (select(petEvents)
          ..where((t) => t.petId.equals(petId))
          ..orderBy([
            (t) => OrderingTerm(
                  expression: t.timestamp,
                  mode: OrderingMode.desc,
                )
          ])
          ..limit(limit))
        .watch();
  }

  Future<int> addFellowshipSync(FellowshipSync sync) =>
      into(fellowshipSyncs).insertOnConflictUpdate(sync);

  Future<List<FellowshipSync>> getAllFellowshipSyncs() =>
      select(fellowshipSyncs).get();

  Future<List<FellowshipSync>> getRecentFellowshipSyncsForPeer(String peerAlias, int sinceMs) {
    return (select(fellowshipSyncs)
          ..where((t) => t.peerAlias.equals(peerAlias) & t.timestamp.isBiggerThanValue(sinceMs)))
        .get();
  }

  /// Cooldown lookup keyed on the peer's PUBLIC KEY.
  ///
  /// This replaces the alias lookup as the primary dedupe, because the alias is
  /// peer-supplied text: "BrightOak" -> "BrightOak2" defeated the 24-hour limit
  /// completely. A public key cannot be renamed without regenerating the
  /// install's identity, so the limit now applies to who you are, not to what
  /// you typed.
  ///
  /// Returns rows for the same key only. Handshakes recorded before the
  /// attestation protocol have a null key and are invisible here — which is why
  /// [getRecentFellowshipSyncsForPeer] is still called alongside it: a user who
  /// synced yesterday under the old protocol must not be able to bank a second
  /// XP grant for the same person today just because the old row has no key.
  Future<List<FellowshipSync>> getRecentFellowshipSyncsForPeerKey(
      String peerKeyB64, int sinceMs) {
    return (select(fellowshipSyncs)
          ..where((t) =>
              t.peerKeyB64.equals(peerKeyB64) &
              t.timestamp.isBiggerThanValue(sinceMs)))
        .get();
  }

  Future<int> addActiveRaid(ActiveRaid raid) => into(activeRaids).insertOnConflictUpdate(raid);
  Future<List<ActiveRaid>> getAllActiveRaids() => select(activeRaids).get();
  Future<ActiveRaid?> getActiveRaidById(String id) => (select(activeRaids)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<bool> updateActiveRaid(ActiveRaid raid) => update(activeRaids).replace(raid);
  Future<int> deleteActiveRaid(String id) => (delete(activeRaids)..where((t) => t.id.equals(id))).go();
  Stream<List<ActiveRaid>> watchActiveRaids() => select(activeRaids).watch();

  Future<int> addRecoveryAction(RecoveryActionRow action) =>
      into(recoveryActions).insert(action);
  Future<RecoveryActionRow?> getRecoveryAction(String eventId) =>
      (select(recoveryActions)..where((t) => t.eventId.equals(eventId)))
          .getSingleOrNull();

  Future<int> addRewardReceipt(RewardReceiptRow receipt) =>
      into(rewardReceipts).insert(receipt);
  Future<RewardReceiptRow?> getRewardReceipt(String eventId) =>
      (select(rewardReceipts)..where((t) => t.eventId.equals(eventId)))
          .getSingleOrNull();

  Future<int> addRaidDamageReceipt(RaidDamageReceiptRow receipt) =>
      into(raidDamageReceipts).insert(receipt);
  Future<bool> hasRaidDamageReceipt(String raidId, String eventId) async {
    final row = await (select(raidDamageReceipts)
          ..where((t) => t.raidId.equals(raidId) & t.eventId.equals(eventId)))
        .getSingleOrNull();
    return row != null;
  }

  Future<int> addRaidVictoryReceipt(RaidVictoryReceiptRow receipt) =>
      into(raidVictoryReceipts).insert(receipt);
  Future<bool> hasRaidVictoryReceipt(String raidId) async {
    final row = await (select(raidVictoryReceipts)
          ..where((t) => t.raidId.equals(raidId)))
        .getSingleOrNull();
    return row != null;
  }

  Future<void> addCircleOutboxEntry(CircleOutboxEntry entry) =>
      into(circleOutboxEntries).insertOnConflictUpdate(entry);

  Future<CircleOutboxEntry?> getCircleOutboxEntry(String outboxId) =>
      (select(circleOutboxEntries)..where((t) => t.outboxId.equals(outboxId)))
          .getSingleOrNull();

  Future<List<CircleOutboxEntry>> getAllCircleOutboxEntries() =>
      (select(circleOutboxEntries)
            ..orderBy([(t) => OrderingTerm(expression: t.createdAtUtcMs)]))
          .get();

  Future<void> updateCircleOutboxStatus(
    String outboxId, {
    required String status,
    int? lastAttemptUtcMs,
    String? errorMessage,
  }) =>
      (update(circleOutboxEntries)..where((t) => t.outboxId.equals(outboxId)))
          .write(CircleOutboxEntriesCompanion(
        status: Value(status),
        lastAttemptUtcMs: Value(lastAttemptUtcMs),
        errorMessage: Value(errorMessage),
      ));

  Future<void> deleteCircleOutboxEntry(String outboxId) =>
      (delete(circleOutboxEntries)..where((t) => t.outboxId.equals(outboxId)))
          .go();

  // ---- v16 Clinical & Metaprogression DAOs ----

  Future<int> renamePet(String id, String newName) =>
      (update(recoveryPets)..where((t) => t.id.equals(id))).write(
        RecoveryPetsCompanion(name: Value(newName)),
      );

  Future<int> addCravingLog(CravingLogRow row) =>
      into(cravingLogs).insertOnConflictUpdate(row);

  Future<int> updateCravingAfter(
    String id, {
    required int intensityAfter,
    required int surfSeconds,
    required String copingTool,
  }) =>
      (update(cravingLogs)..where((t) => t.id.equals(id))).write(
        CravingLogsCompanion(
          intensityAfter: Value(intensityAfter),
          surfSeconds: Value(surfSeconds),
          copingTool: Value(copingTool),
        ),
      );

  Future<List<CravingLogRow>> getRecentCravingLogs({int limit = 100}) =>
      (select(cravingLogs)
            ..orderBy([
              (t) => OrderingTerm(
                    expression: t.createdAtUtcMs,
                    mode: OrderingMode.desc,
                  ),
            ])
            ..limit(limit))
          .get();

  Stream<List<CravingLogRow>> watchRecentCravingLogs({int limit = 100}) =>
      (select(cravingLogs)
            ..orderBy([
              (t) => OrderingTerm(
                    expression: t.createdAtUtcMs,
                    mode: OrderingMode.desc,
                  ),
            ])
            ..limit(limit))
          .watch();

  Future<int> addCounterLapse(CounterLapseRow row) =>
      into(counterLapses).insertOnConflictUpdate(row);

  Future<List<CounterLapseRow>> getCounterLapses(String counterId) =>
      (select(counterLapses)
            ..where((t) => t.counterId.equals(counterId))
            ..orderBy([
              (t) => OrderingTerm(
                    expression: t.lapseMs,
                    mode: OrderingMode.desc,
                  ),
            ]))
          .get();

  Future<List<CounterLapseRow>> getAllCounterLapses() =>
      (select(counterLapses)
            ..orderBy([
              (t) => OrderingTerm(
                    expression: t.lapseMs,
                    mode: OrderingMode.desc,
                  ),
            ]))
          .get();

  Future<int> upsertEncryptedWorksheet(EncryptedWorksheetRow row) =>
      into(encryptedWorksheets).insertOnConflictUpdate(row);

  Future<EncryptedWorksheetRow?> getEncryptedWorksheet(String id) =>
      (select(encryptedWorksheets)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<List<EncryptedWorksheetRow>> getAllEncryptedWorksheets() =>
      select(encryptedWorksheets).get();

  Future<int> upsertMetaprogressionState(MetaprogressionStateRow row) =>
      into(metaprogressionStates).insertOnConflictUpdate(row);

  Future<MetaprogressionStateRow?> getMetaprogressionState([
    String id = 'active_meta',
  ]) =>
      (select(metaprogressionStates)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Stream<MetaprogressionStateRow?> watchMetaprogressionState([
    String id = 'active_meta',
  ]) =>
      (select(metaprogressionStates)..where((t) => t.id.equals(id)))
          .watch()
          .map((rows) => rows.isEmpty ? null : rows.first);

  Future<int> getPetEventsSparksSince(String petId, int sinceUtcMs) async {
    // The exempt-type filter used to run in Dart over every matching row;
    // `pet_events` is never pruned, so the cost grew without bound. It now
    // runs in SQL alongside the pet/time/sparks filters.
    const exemptTypes = <String>{
      'walk_verified',
      'quest_completed',
      'battle_completed',
      'meeting_peer_attestation',
      'action_walk_verified',
      'action_quest_completed',
      'action_battle_completed',
      'action_meeting_peer_attestation',
      'raid_victory',
      // Pet-service exempt streams (RecoveryPetService._applyReward, M4):
      // a meeting, a walk, or a milestone chip always pays in full and
      // never consumes the daily allowance — on either grant path, so
      // they are excluded from this shared ledger sum too.
      'meeting',
      'walk',
    };
    final rows = await (select(petEvents)
          ..where(
            (t) =>
                t.petId.equals(petId) &
                t.timestamp.isBiggerOrEqualValue(sinceUtcMs) &
                t.sparksDelta.isBiggerThanValue(0) &
                t.eventType.isNotIn(exemptTypes),
          ))
        .get();
    var total = 0;
    for (final row in rows) {
      // Milestone chips are `milestone_<label>`; the prefix is the type
      // (dynamic, so the SQL exempt set above cannot list them). They pay
      // in full and never consume the daily allowance (M4).
      if (row.eventType.startsWith('milestone_')) continue;
      total += row.sparksDelta;
    }
    return total;
  }

  // ---- v18 backup / integrity primitives ----
  //
  // Track 3 of the 2026-12-04 adversarial audit: no backup/integrity
  // primitive anywhere — zero `VACUUM INTO`, zero `PRAGMA quick_check`, zero
  // backup/restore flow. The only `File.copy` in `lib/` was a user-picked PDF
  // import, not the database, and copying a live WAL database file by hand
  // is exactly how a backup goes stale/corrupt (recent writes live in the
  // `-wal` file). These two methods are the primitive; no UI calls them yet.

  /// Exports a compacted snapshot of the live database to [destination].
  ///
  /// `VACUUM INTO` is the correct live-backup primitive: it is atomic, it
  /// compacts, and it reads through the live connection, so it never copies
  /// a half-written `-wal` file. An existing file at [destination] is
  /// replaced; missing parent directories are created.
  ///
  /// Must NOT be called inside [transaction]: SQLite refuses to run `VACUUM`
  /// inside one. The [destination] path is escaped for the SQL string
  /// literal (single quotes doubled); it is a local file path, never
  /// user-typed SQL.
  ///
  /// Encryption caveat, stated rather than assumed: whether the snapshot
  /// carries the SQLCipher encryption of the live database was NOT verified
  /// from this VM — host tests run stock SQLite, where the snapshot is
  /// necessarily plaintext. Before treating a backup file as encrypted,
  /// confirm on device that it opens only with the app key (and that
  /// `hasPlaintextSqliteHeader` is false on it).
  Future<void> exportDatabaseBackup(File destination) async {
    await destination.parent.create(recursive: true);
    if (await destination.exists()) {
      await destination.delete();
    }
    final escapedPath = destination.path.replaceAll("'", "''");
    await customStatement("VACUUM INTO '$escapedPath'");
  }

  /// Runs `PRAGMA quick_check` and returns every row it reports.
  ///
  /// Returns `['ok']` when the B-trees are healthy; otherwise the returned
  /// lines name the corruption. This checks page structure, not foreign
  /// keys — for orphan rows use `PRAGMA foreign_key_check`, which is a
  /// separate query because it answers a separate question.
  Future<List<String>> checkDatabaseIntegrity() async {
    final rows = await customSelect('PRAGMA quick_check').get();
    return rows.map((r) => r.read<String>('quick_check')).toList();
  }
}

const _kDbKeyStorageKey = 'recovery_db_sqlcipher_key_v1';

class DatabaseKeyInaccessibleException implements Exception {
  final String message;
  final Object? cause;
  const DatabaseKeyInaccessibleException(this.message, {this.cause});
  @override
  String toString() => 'DatabaseKeyInaccessibleException: $message';
}

class DatabaseEncryptionException implements Exception {
  final String message;
  const DatabaseEncryptionException(this.message);
  @override
  String toString() => 'DatabaseEncryptionException: $message';
}

String _generateKeyHex() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(32, (_) => rnd.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

LazyDatabase _openEncryptedConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory().timeout(const Duration(seconds: 4));
    final file = File(p.join(dbFolder.path, 'recovery_companion_secure.db'));
    // Fail closed on every platform: without this, a non-SQLCipher build on
    // iOS/macOS/Windows/Linux silently ignores PRAGMA key and runs plaintext.
    return openEncryptedDatabaseConnection(file: file, enforceSqlCipher: true);
  });
}

QueryExecutor openEncryptedDatabaseConnection({
  required File file,
  FlutterSecureStorage storage = const FlutterSecureStorage(),
  bool enforceSqlCipher = false,
}) {
  return LazyDatabase(() async {
    if (Platform.isAndroid) {
      try {
        await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions().timeout(const Duration(seconds: 4));
      } catch (_) {}
      // P7 (X-M7): the SQLCipher library override used to be registered
      // here with `open.overrideFor`. Overrides live in per-isolate
      // static state in `package:sqlite3`, so a main-isolate registration
      // is invisible to the background isolate that now opens the
      // database — registering it here would silently leave the
      // background connection on stock SQLite. It moved into
      // `isolateSetup` below, which Drift runs in the background isolate
      // before opening the file. The old-Android workaround above stays
      // here: it uses a MethodChannel, which cannot run in the
      // background isolate.
    }

    final dbFileExists = file.existsSync() && file.lengthSync() > 0;
    String? key;
    try {
      key = await storage.read(key: _kDbKeyStorageKey).timeout(const Duration(seconds: 4));
    } catch (e) {
      if (dbFileExists) {
        throw DatabaseKeyInaccessibleException(
          'Failed to retrieve database encryption key from secure storage while existing encrypted database is present: $e',
          cause: e,
        );
      }
      key = null;
    }

    if (key == null || key.isEmpty) {
      if (dbFileExists) {
        throw const DatabaseKeyInaccessibleException(
          'Existing encrypted database found, but database encryption key is missing from secure storage. '
          'Refusing to generate a replacement key to prevent user data loss or corruption.',
        );
      }
      key = _generateKeyHex();
      try {
        await storage.write(key: _kDbKeyStorageKey, value: key).timeout(const Duration(seconds: 4));
      } catch (e) {
        throw DatabaseKeyInaccessibleException(
          'Failed to persist new database encryption key to secure storage: $e',
          cause: e,
        );
      }
    }

    // Format guard before the key is interpolated into SQL: the only
    // legitimate key is the 64 lowercase hex chars `_generateKeyHex`
    // produces. A stored key that fails this (corrupted, tampered with, or
    // written by an older format) must fail closed here rather than be
    // interpolated into `PRAGMA key`, where a quote could break out of the
    // string literal, or be silently ignored by stock SQLite.
    // `key` is provably non-null here (null/empty either throws above or
    // is replaced by a generated key), so only the format needs checking.
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(key)) {
      throw const DatabaseEncryptionException(
        'Database encryption key is not a 64-character lowercase hex string. '
        'Refusing to open the database rather than interpolating a malformed key into SQL.',
      );
    }

    // P7 (X-M7): Drift on a background isolate. The SQLCipher key is
    // resolved above, on the main isolate, because secure-storage channel
    // calls cannot run in the background isolate's `setup`. Only the
    // resolved key string and `enforceSqlCipher` (both sendable values)
    // are captured by the closures Drift sends across; the `setup`
    // pragmas below run on the background (opening) isolate, and the
    // library overrides run in `isolateSetup` before the file opens.
    return NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        rawDb.execute("PRAGMA key = \"x'$key'\"");
        rawDb.execute('PRAGMA cipher_page_size = 4096');
        rawDb.execute('PRAGMA kdf_iter = 256000');

        // M7: connection pragmas, set explicitly. Drift 2.31's
        // NativeDatabase does not document setting any of these, and the
        // pub cache is not available on the build VM to verify its
        // sources — so the app states its requirements rather than
        // inheriting them. Stock SQLite defaults would otherwise apply
        // (DELETE journal, synchronous FULL, busy_timeout 0, ~2 MB
        // cache): no concurrent readers during writes, and a second
        // connection fails immediately with "database is locked" instead
        // of waiting. WAL is persistent per file; synchronous /
        // busy_timeout / cache_size are per connection and `setup` runs
        // on every open, so all four are (re)asserted here.
        rawDb.execute('PRAGMA journal_mode = WAL');
        rawDb.execute('PRAGMA synchronous = NORMAL');
        rawDb.execute('PRAGMA busy_timeout = 5000');
        rawDb.execute('PRAGMA cache_size = -64000');

        if (enforceSqlCipher || Platform.isAndroid) {
          final cipherRows = rawDb.select('PRAGMA cipher_version');
          if (cipherRows.isEmpty ||
              cipherRows.first.values.isEmpty ||
              cipherRows.first.values.first == null ||
              cipherRows.first.values.first.toString().isEmpty) {
            throw const DatabaseEncryptionException(
              'SQLCipher is not active: PRAGMA cipher_version returned empty. '
              'Standard SQLite was loaded instead, which silently ignores PRAGMA key and leaves data unencrypted.',
            );
          }
        }
      },
      isolateSetup: () {
        // Runs in the background isolate, before the database opens.
        // `open.overrideFor` registrations are per-isolate statics in
        // `package:sqlite3` (see `OpenDynamicLibrary`), so they must be
        // made here — a main-isolate registration never reaches this
        // isolate, and without it Android would open stock SQLite and
        // the `PRAGMA key` above would be silently ignored. Only
        // top-level/static callables may be sent across: `openCipherOnAndroid`
        // is a top-level function, and `resolveLinuxSqlCipher` is a static
        // method re-resolved inside this isolate (its `DynamicLibrary`
        // result is created here, never sent across).
        if (Platform.isAndroid) {
          try {
            open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
          } catch (_) {}
        } else if (Platform.isLinux) {
          final lib = RecoveryDatabase.resolveLinuxSqlCipher();
          if (lib != null) {
            try {
              open.overrideFor(OperatingSystem.linux, () => lib);
            } catch (_) {}
          }
        }
      },
    );
  });
}
