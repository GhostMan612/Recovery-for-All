## GGUF store: point the shared store at the storage root (SPEC D2)

Draft PR from the Wave 2 reconciliation loop (coordinator-verified diff before opening).

### The decision
Glenn locked the root path (6 Dec 2026 21:14 CST, StoryWeaver chat; same path pasted into the Recovery chat 21:13 CST): the canonical shared GGUF folder for all Sovereign apps is `/storage/emulated/0/.Sovereign_GGUFs` — the internal-storage root, NOT `Documents/.Sovereign_GGUFs`. This supersedes SPEC v1 D2 (Documents parent). The program-wide spec correction (D2 in `~/workspace/shared-gguf-store/SPEC.md`) was made in the same lane — decision recorded there, plus a note that HuntingDog and MemoirForge still ship Documents and need their own re-point (spec-only, not done here).

### What this PR changes (5 files, +30/−14, vs `da374cf`)
- `lib/services/shared_gguf_store_service.dart`: header comment + `pickAndSetupFolder()` docs now state the canonical parent is the storage root; `parentName` fallback changed `'Documents'` → `'Internal storage'`.
- `lib/screens/settings_screen.dart`: onboarding explainer now steers the user to "the top level of your phone's internal storage (the screen that lists folders like DCIM, Documents and Download)"; the displayed path is `Internal storage/.Sovereign_GGUFs` until a real grant names the parent.
- `android/app/src/main/kotlin/com/recoveryforall/SharedGgufStoreChannel.kt`: KDoc updated (canonical parent is the storage root).
- `lib/services/shared_gguf_models.dart`: doc comment updated (was "e.g. `Documents`").
- `test/shared_gguf_store_test.dart`: mock tree/folder URIs updated to the root (`tree/primary%3A`, `primary%3A.Sovereign_GGUFs`); `parentName` expectation `'Internal storage'`.
- Deliberately untouched: `lib/services/gguf_model_service.dart` — its `getApplicationDocumentsDirectory()` is the app-private legacy store dir, NOT the SAF parent.

### Honest limitation (from the builder's code read — not hidden)
Nothing in the code prevents the user from picking a different parent (e.g. Documents) instead of the root — if they do, `.Sovereign_GGUFs` is created inside Documents, i.e. a second, non-shared folder. The re-point relies on the onboarding guidance, not on a picker constraint, because the Dart side passes **no initial URI at all** (`pickTreeLauncher.launch(null)` with `ActivityResultContracts.OpenDocumentTree()`; there is no code path that tries to start the picker at Documents, Download, or the root) and SAF offers no way to force the root. The picker opens wherever the system file manager defaults (typically the last-used location or the top level of internal storage, varying by OEM).

### What the picker actually does (from the code — no device leg claimed)
The SAF tree picker on Android 11+ generally cannot take the storage root as its initial URI, and this implementation does not try: `pickTree` opens at the system default, and the onboarding copy guides the user to navigate to the top level of internal storage and pick it. If a `.Sovereign_GGUFs` folder already exists there (created by another Sovereign app), it is adopted — never duplicated — and **no second folder is created inside Documents**. If the folder isn't there, the channel creates it at the root. **The on-device leg was not run — it stays specced for Glenn's Moto G** (pick the root, confirm the folder lands at `/storage/emulated/0/.Sovereign_GGUFs`, confirm an existing folder is adopted).

### Gates
Builder-reported (in-worktree): `flutter analyze` 0 issues, touched-area tests green, invariants/colors PASS. CI on this head is the backstop.

### Base
Branch off main `da374cf`. No overlap with the #123 hygiene merge (verified by the coordinator), so it should merge cleanly onto current main.
