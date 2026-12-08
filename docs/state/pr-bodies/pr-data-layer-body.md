## Wave 2 data layer — Dart P7 + P8

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff + gates before opening).

### What it does
- **P7 — Drift on a background isolate (X-M7):** `openEncryptedDatabaseConnection` now returns `NativeDatabase.createInBackground(file, setup: …, isolateSetup: …)`. Key resolution still happens on the main isolate inside the `LazyDatabase` opener (secure-storage channel calls can't run in background `setup`); only the resolved key string + `enforceSqlCipher` are captured by the sent closures. WAL/pragmas/cipher check unchanged in `setup`, now running on the opening (background) isolate.
- **P8 — atomic writes (X-M8, x-m19):**
  - `custom_workbook_screen.dart`: `_import()` now calls new top-level `copyFileAtomically` (`.tmp` copy + rename). Changes inside `_import()` are only the copy lines, per the qa-guards rebase instruction; the helper sits outside the function.
  - `map_tile_cache.dart`: `fetchAndCache` writes `.tmp` + `flush: true`, verifies written length == response length, then renames. Read path validates cached bytes (`isValidTileBytes`: non-empty + PNG/JPEG/WebP/GIF magic) before decode; failures take the existing delete-and-refetch branch.
  - `pet_home_screen.dart` + `chronicle_share_card.dart`: `flush: true` on the share-PNG writes.

### Design point the plan didn't spell out
`open.overrideFor` registrations are **per-isolate statics** in `package:sqlite3` (verified in `sqlite3-2.9.4` `load_library.dart`), so the old main-isolate registration would have silently left the background connection on stock SQLite. The overrides moved into Drift 2.31's `isolateSetup`, which runs in the background isolate before the file opens (`openCipherOnAndroid` is a top-level function; Linux re-resolves `resolveLinuxSqlCipher()` inside that isolate so no `DynamicLibrary` crosses). The old-Android MethodChannel workaround stays on the main isolate.

### Deviations / things the reviewer needs to know
1. **Test matcher change (P7, required):** Drift wraps background-isolate `setup` failures in `DriftRemoteException`. The SQLCipher negative test (`play_store…:752`) now asserts `remoteCause is DatabaseEncryptionException` instead of the bare type. The fail-closed property is unchanged (same inner exception + message, open still refuses), and no production code catches that type — only this test asserts on it. The malformed-key and key-inaccessible tests still throw the bare types (they run on the main isolate).
2. **`File.copy` has no `flush` knob** — workbook atomicity is copy-to-`.tmp` + rename; the rename is the atomic commit point. Noted in the helper's doc comment.
3. **Tile "checksum":** no stored checksum exists to compare against, so validation is size + magic + the decoder's own CRC (a truncated/bit-flipped PNG fails decode). Documented in code, including the known limit (a future tile format outside the four magics would refetch on every load).
4. **Backlog (not built, scope freeze):** a crashed tile write can orphan one `<tile>.tmp` per tile (overwritten on next fetch; eviction ignores `.tmp`); `exportDatabaseBackup`'s delete-before-vacuum shape (x-m16) untouched.

### Gates (builder, in-worktree)
- `flutter analyze`: 0 issues
- `flutter test`: **1,298 passed, 1 skipped, 0 failed** — full suite in per-file/per-dir chunks (DB files: `atomic_writes` 8, `database_pragmas` 1, `schema_migration` 51/51, `play_store` 66 passed + 1 skipped)
- `verify_invariants.py`: 14/14 PASS; `verify_no_hardcoded_colors.py`: PASS

### Notes
- P7 device check (app startup + a large query, no UI-isolate jank) is Glenn-side as specced.
- `blueprints/recovery_all_code.md` was **not** regenerated (per-lane regen of the generated file would collide at merge — coordinator's call).

### Base
Branch off main `8288edf`. Rebase onto current main if GitHub reports a conflict (likely in `recovery_database.dart` vs merged schema v19 and in `custom_workbook_screen.dart` vs merged #118 — P8 owns the copy lines only).
