# Global shared GGUF path — design

Date: 7 Dec 2026. Author: Phoenix (global shared-GGUF-path researcher).
Status: **ADOPTED 2026-12-07 ~16:06 CST — Glenn adopted the hardened status quo (decision 1). Build list §3 items 1–4 + 6 dispatched to the six repos; item 5 (deletion guard) DECIDED 7 Dec 2026 ~16:13 CST — lease/refcount in `models.json` (30-day stale lease) — build dispatched to the six repos; mechanism 2 is phase 2, gated on device legs T3–T6. Path choice DECIDED 7 Dec 2026 ~16:44 CST — Glenn kept the shared folder; the scan-in-place picker alternative is closed.** Glenn's instruction (MemoirForge chat, 13:25 CST): "Global, we must figure out the way that android lets us make it so all apps use the same global path for GGUFs."

## 0. The question, restated

One folder, every Sovereign AI app reading from it, each model downloaded once. The folder is already decided: `Documents/.Sovereign_GGUFs` — Glenn's plain-words call, 6 Dec 2026 22:13 CST (reversing the 21:14 root lock; root is out). The open question this doc answers is not *where* the folder lives but *how Android lets all the apps use the same path* — whether the current per-app SAF design already does it, and if not, which mechanism should replace or extend it.

## 1. Fixed constraints (verified, not re-litigated)

- **Storage root is not obtainable via SAF.** On Android 11+ (API 30+), `ACTION_OPEN_DOCUMENT_TREE` cannot grant the internal-storage root, a reliable SD-card root, or the `Download` directory. Source: https://developer.android.com/training/data-storage/shared/documents-files — "Access restrictions" section, verified live 7 Dec 2026 (page crawled <1 min before read): *"On Android 11 (API level 30) and higher, you cannot use the `ACTION_OPEN_DOCUMENT_TREE` intent action to request access to the following directories: The root directory of the internal storage volume… The `Download` directory."* The path `/storage/emulated/0/.Sovereign_GGUFs` is therefore **not** obtainable through the spec's SAF mechanism. (verified)
- **`Android/data/` is closed on every documented route.** `ACTION_OPEN_DOCUMENT` and `ACTION_OPEN_DOCUMENT_TREE` cannot touch `Android/data/` or `Android/obb/` or their subdirectories (same page, verified); *"On Android 11, apps can no longer access files in any other app's dedicated, app-specific directory within external storage"* (https://developer.android.com/about/versions/11/privacy/storage, verified); even `MANAGE_EXTERNAL_STORAGE` cannot access another app's app-specific directories (https://developer.android.com/training/data-storage/manage-all-files, verified). Glenn's 6 Dec suggestion of `android/data/llama.cpp/models/` is **out, decisively** — and `llama.cpp` is a library, not a package, so no app can claim that path as its own app-specific directory. (verified)
- **Current spec (v1):** `~/workspace/shared-gguf-store/SPEC.md` — D2 canonical parent Documents, D3 SAF-only, per-app tree grant via `takePersistableUriPermission`, fd-path loading (`/proc/self/fd/<n>`), SHA-256 before first load (D4), `models.json` index (D7). Shipped: MemoirForge (`fb61131`, `CANONICAL_PATH = "Documents/.Sovereign_GGUFs"` in `SharedGgufStore.kt:586`), HuntingDog (`fc108c1`, shared-store picker wiring landed), LexiForge (`0a57ee4`), StoryWeaver (`8eab380`). (verified against live clones, 7 Dec 2026)

## 2. Mechanism verdicts

| # | Mechanism | Verdict |
|---|---|---|
| 1 | Status quo: each app SAF-picks the same `Documents/.Sovereign_GGUFs` | **WORKS — recommended (hardened, §3)** |
| 2 | URI-permission sharing between siblings (`grantUriPermission` + `takePersistableUriPermission`) | **WORKS-WITH-CAVEATS — runner-up, phase 2 (§4)** |
| 3 | Host/provider app (ContentProvider + ParcelFileDescriptor) | **Workable, not recommended as v1 — fallback only (§5)** |
| 4 | `MANAGE_EXTERNAL_STORAGE` (all-files access) | **OUT except a genuine file-manager host, conditionally (§6)** |
| 5 | `sharedUserId` | **OUT (§7)** |
| 6 | MediaStore / Downloads collection | **OUT (§7)** |
| 7a | `EXTRA_INITIAL_URI` convergence hint | **IN as a UX aid inside mechanism 1, not a mechanism (§3)** |
| 7c | StorageManager / StorageVolume | **OUT as sharing; volume discovery only (§7)** |
| 7d | `getExternalFilesDir` shared via symlink / well-known path | **OUT (§7)** |
| 7e | Cross-profile / DevicePolicy / CompanionDevice | **OUT (§7)** |

### 2.1 Mechanism 1 — Status quo: WORKS (verified)

Each app independently picks the same folder and persists its own grant. This **already satisfies "one global path"** in the storage sense — same folder, each model downloaded once — *provided the user picks the same parent in every app*. What is missing is not a new mechanism but hardening (see §3).

What works today (verified):
- `ACTION_OPEN_DOCUMENT_TREE` grants a directory tree; Documents is not on the API-30+ restriction list. Source: SAF guide, verified live.
- Persisted grants survive reboots: `takePersistableUriPermission` — *"Once taken, the permission grant will be remembered across device reboots"* (ContentResolver API reference, verified).
- Files in shared storage remain after an app is uninstalled (SAF guide, verified) — models survive any single app's uninstall.
- Shipped code grounds it (MemoirForge `SharedGgufStore.kt`, read-only): `persistGrant()` takes read+write and stores the tree URI; `hasGrant()` checks `persistedUriPermissions`; `grantLost()` = stored URI but no grant; `adoptOrCreateFolder()` adopts an existing `.Sovereign_GGUFs` inside the picked parent — *"If the folder already exists there (created by another Sovereign app), it is adopted — never a second one"*; `writeIndex()` is temp-file + rename (atomic publish); `openForLoad()` opens via `ContentResolver.openFileDescriptor` → `/proc/self/fd/<n>`; SHA-256 before first load.

Failure modes (status labels from track A):
- **Grant revoked:** app re-prompts with the same flow, never silently falls back to private download. (Behaviour verified in code; the Settings revoke UI itself is untested — no documented revoke UI was found; documented revocation paths are app-side `releasePersistableUriPermission` and uninstall.)
- **App reinstalled:** grant is dropped (assumed — grants keyed by package + user, not restored on reinstall; third-party source, not AOSP-verified) and the stored URI string is gone; app must re-pick. Models survive (verified).
- **App data cleared:** stored URI string is definitely wiped; whether the system-side persisted grant in `/data/system/urigrants.xml` survives clear-data is **untested** — needs a device leg. If it survives, the app could recover by enumerating `getPersistedUriPermissions()`; MemoirForge does not currently attempt that recovery.
- **Folder moved/deleted/renamed (via Files app):** the tree URI addresses the Documents parent by document ID, so the parent grant survives — but `resolveFolder()` finds the folder **by name**, so a rename makes lookup fail and `adoptOrCreateFolder()` silently creates a **new empty** folder; models are orphaned in the renamed folder and would be re-downloaded. Delete → same, but models are actually gone. (Assumed, derived from code + SAF semantics; fixable by storing the folder's document ID at setup instead of resolving by name — not built.)
- **Two apps writing `models.json` concurrently:** no cross-process lock exists in the SAF API. Writes are temp+rename (atomic publish, no torn file), but the flow is read-modify-write, so last-writer-wins: entries the loser hadn't read yet are lost. Index is advisory and `scan()` rebuilds it from the folder, so this loses metadata, not models. Concurrent same-model downloads can also create two same-name documents. (Assumed — no locking documented; race reasoning.)
- **One app deletes a model another app is using:** no refcounting/usage tracking in v1. A loader holding an open fd keeps working until unload (fd stays valid after unlink — assumed, POSIX semantics); after unload the file is gone and the other app's next scan drops it; it must re-download. SHA-256 prevents loading a corrupt replacement, but nothing prevents the delete. (Assumed; deletion guard not built.)
- **User picks a different parent in each app:** two folders result. Nothing in code prevents this; SPEC §10 already records it as a known v1 limitation. (Verified, code + spec.)

### 2.2 Mechanism 2 — URI-permission sharing: WORKS-WITH-CAVEATS (verified against AOSP master)

One app that holds a persisted SAF grant shares it with a sibling via `Context.grantUriPermission()` (or an explicit Intent carrying the URI + flags) and the sibling calls `takePersistableUriPermission()`. This is the most promising alternative, and the API path is real — but it has 9 exact caveats.

Verified (AOSP master, `UriGrantsManagerService.java`, read live this pass):
- `grantUriPermission()` **can** carry `FLAG_GRANT_PERSISTABLE_URI_PERMISSION`: the grant path calls `perm.grantModes(modeFlags, owner)`, and `UriPermission.grantModes` reads the persistable flag into `persistableModeFlags` — the flag is not stripped.
- The receiver **can** then `takePersistableUriPermission()` and keep it across reboots: the take requires an existing grant whose `persistableModeFlags` cover the requested modes, else `SecurityException: "No persistable permission grants found for UID …"`; once taken, `persistedModeFlags` is written to `/data/system/urigrants.xml` and survives reboots.
- The granting app **must** itself hold persistable-strength access (else `SecurityException`); an app that has done picker + `takePersistableUriPermission` satisfies this.
- **No same-signing-key requirement** at the OS level: `checkGrantUriPermissionUnlocked` contains no signature/certificate check. Its gates are (1) the provider allows granting, (2) the caller holds the URI permission. Consequence: the OS cannot restrict sharing to siblings — any holder can grant to any package; the sibling list must be enforced in app code.
- **Grant survives the granting app being uninstalled** (verified from code): the `UriPermission` record's `sourcePkg` is the *provider's* package (`com.android.externalstorage`), not the granting app; uninstalling the granter removes only records where the granter is the target. Granter data-clear is assumed the same (not device-tested).
- `getPersistedUriPermissions()` returns grants persisted **to** the calling app (receiver can detect an already-shared grant at startup); `getOutgoingPersistedUriPermissions()` is filtered by `sourcePkg == packageName`, and for a re-granted SAF URI `sourcePkg` is the provider, **not** the granter — so the granter **cannot** enumerate which siblings it has shared with via the OS API. Sibling bookkeeping must live in app state.
- The 512 persisted-grants-per-package cap (`MAX_PERSISTED_URI_GRANTS = 512`, AOSP) is irrelevant at this scale (one grant per app).

Caveats (exact):
- **C1 — UNTESTED:** `ExternalStorageProvider`'s manifest `grantUriPermissions` value was not verified in this pass. Failure mode is loud (`SecurityException` at grant time). One device test settles it.
- **C2 — verified:** granter must hold persistable-strength access.
- **C3 — verified:** receiver must take the grant; a merely-received Intent grant without `takePersistableUriPermission` dies with the process/reboot.
- **C4 — verified:** receiver must be installed at grant time; `<queries>` needed for discovery (package-visibility doc).
- **C5 — UNTESTED:** receiver data-clear survival. The single most important device test for mechanism 2.
- **C6 — UNTESTED:** user-revocation cascade. Per-target records suggest a sibling survives a granter-only revoke; a provider-level revoke may kill all.
- **C7 — UNTESTED:** sharing the picked **tree** URI shares the whole Documents tree, not just `.Sovereign_GGUFs`. Prefer granting the `.Sovereign_GGUFs` child document URI — the granter's tree grant covers descendants via prefix matching (verified in code) — but this is untested on device.
- **C8 — verified:** no OS-level sibling allowlist; any holder can re-grant onward to any package and can revoke other holders' grants while it holds its own. Trusted-sibling-only; enforce the list in code.
- **C9 — verified:** no same-signing-key requirement — the mechanism would equally work for non-sibling apps; the restriction is policy, not platform.

What mechanism 2 does **not** remove: one Sovereign app must still do the picker once (the first installed one); there must be a trigger/channel for sharing (receiver asks a known sibling, or granter offers on install); if no sibling holds a grant, the receiver falls back to the picker. If the granter is later uninstalled, existing receivers keep access (verified-by-code) but *new* receivers have no granter — fallback to picker or another installed sibling is required.

### 2.3 Mechanism 3 — Host/provider app: workable, NOT recommended as v1 (verified)

One app (e.g. Sovereign File Manager, or a dedicated store app) owns the folder and exposes files to siblings via an exported `ContentProvider` + `ParcelFileDescriptor`. Verified findings:
- **The host still needs its own storage grant.** A provider is an IPC interface, not a storage bypass: the host must do the v1 SAF flow itself (once instead of five times) or hold `MANAGE_EXTERNAL_STORAGE`. (Verified — content-provider-creating guide.)
- **FileProvider is the wrong tool for a SAF host:** it needs a `java.io.File` via `getUriForFile()`; a SAF-backed file has none. SAF-host ⇒ custom `ContentProvider` proxying the SAF fd.
- **The mmap double-hop is UNTESTED:** the fd path is SAF-fd → host `openFile()` → Binder dup → sibling `/proc/self/fd/<n>` → `llama_model_load_from_file`. It *should* hold iff the host returns a real-file fd, never a pipe/socket/proxy fd — the llamadart `setModelFromFileDescriptor` doc (verified, live) states a pipe provider is **not supported** and the fallback is copying the model into app cache, which defeats the dedupe. Device proof required before any commitment.
- **Must be exported** (`exported="true"`), and access is restricted by a `signature` custom permission — which only works if **all** host + sibling apps share one signing certificate (verified — permission-element doc). If each app has its own Play App Signing key, `signature` fails closed for every sibling; the fallback is `signature|knownSigner` (API 31+, `android:knownCerts` with SHA-256 digests, verified). Glenn's actual signing setup is **assumed, not verified** — it must be confirmed in Play Console / keystore inventory before this design proceeds. A custom permission with no `protectionLevel` defaults to `normal` (auto-granted to any app) — not a security boundary.
- **Failure modes (verified mechanism, assumed consequences):** host not installed ⇒ siblings have no models at all (authority lookup fails); host uninstalled ⇒ all apps lose models simultaneously; host's own grant revoked ⇒ every sibling fails identically and no sibling can repair it (only the host's re-pick can); host update with a contract change or an `onCreate()` crash breaks all siblings at startup (providers run before `Application.onCreate()`). Whether a sibling query wakes a **force-stopped** host process is **UNTESTED** — if it does not, a user force-stopping the file manager silently bricks AI in all siblings until they manually reopen the host. Signing-key/install-order mismatch is **untested** as a device behaviour.
- **What changes vs v1:** per-app picker gone in siblings (replaced by `<queries>` + contract + host discovery), kept once in the host; scan becomes `ContentResolver.query()` over the provider's cursor; `models.json` ownership moves to the host (sole writer ideally); SHA-256-before-load stays unchanged; fd loader stays in shape with the fd source changed; downloader moves to the host; suggester/fit math stay.
- **Verdict:** technically workable and the only pattern that removes the per-app picker, but it trades five independent, self-repairable SAF grants for one shared dependency with fleet-wide blast radius, plus an unverified mmap hop and a signing-certificate precondition. Revisit only with (a) Moto G proof of the mmap hop, (b) a confirmed signing design, and (c) a specified host-missing fallback (per-app SAF re-pick) — which, once built, largely negates the pattern's simplicity win.

### 2.4 Mechanism 4 — `MANAGE_EXTERNAL_STORAGE`: OUT except a genuine file-manager host (verified)

- OS grant (verified — manage-all-files doc): declare in manifest → `ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION` → user toggles "Allow access to manage all files" in Settings → `Environment.isExternalStorageManager()`. Grants read/write to all files in shared storage including direct file-path access — but **still cannot** access another app's app-specific directories.
- Play policy (verified — Play Console Help, answer/9956427, crawled 7 Dec 2026): Google Play restricts all-files access; *"You should only access the All files access permission when your app cannot effectively make use of the more privacy-friendly best practices, such as the Storage Access Framework or the MediaStore API"*; usage *"must fall within permitted uses and must be directly tied to the core functionality of the app"*; permitted uses are file managers, backup and restore apps, anti-virus apps, document management apps, on-device search, disk/folder encryption, device migration. A Permissions Declaration Form + Google Play approval is required. *"Apps that fail to meet policy requirements or do not submit a Permissions Declaration Form may be removed from Google Play."* "Media Files access" and "Any File selection activity where the user manually selects individual files" are listed as invalid uses.
- Per-category verdicts (verified policy, assessed risk):
  - **Sovereign File Manager (general file manager): plausibly approvable — LOW–MEDIUM risk, conditional.** The classic qualifying category, *if* its core purpose genuinely is file management outside app-specific storage, that is prominently documented in the app's description, the declaration justifies why SAF is insufficient, and the GGUF-host role is disclosed (an undisclosed secondary use is the policy's *"extend its use to undisclosed … purposes"* violation). A thin wrapper whose only real function is serving GGUFs does not qualify.
  - **MemoirForge, StoryWeaver, HuntingDog, IndiOSINT, LexiForge, Recovery-for-All, Metro-IntelliTrip: reject — VERY HIGH risk.** No permitted use covers journaling, reading, outdoors, genealogy, etymology, recovery, or transit; SAF is a working alternative, so both the permitted-use test and the "no alternative" test fail. (Metro-IntelliTrip uses no GGUF/LLM path at all, so MES would be pure risk with no benefit.)
  - **Dedicated GGUF-store host app: reject — HIGH risk.** "Serve model files to sibling apps" is not a permitted use as Play defines it; a temporary exception would require proving SAF has a *"substantially detrimental impact"* on a core feature — but SAF demonstrably works for this exact job (v1), so the exception case collapses.
- **Host-only MES is the only viable MES shape** (verified premise: the grant and the policy are per-app — only the declaring app files a declaration). The fleet's Play risk concentrates in the host, and that only helps if the host is the genuine file manager, not a dedicated store app.
- **Sideloaded angle (verified-by-scope, not by explicit sentence):** the OS mechanism has no Play step — a sideloaded APK can obtain all-files access via the Settings toggle without any Play declaration. No doc found states this exemption explicitly; it follows from the documented scope of each gate. Corollaries: the same binary uploaded to Play *is* gated; the user must still manually enable the toggle per app; Glenn's Play publisher setup (`com.recoveryforall`) means the Play verdict governs any app he intends to list on Play.
- The spec's existing D3 line — *"No `MANAGE_EXTERNAL_STORAGE` (Play rejects it for these apps)"* — is **verified as correct** for every app except a genuine general file manager.

### 2.5 Mechanism 5 — `sharedUserId`: OUT (verified)

- Deprecated as of API 29: *"Shared user IDs cause non-deterministic behavior within the package manager. As such, their use is strongly discouraged and might be removed in a future version of Android. Instead, use proper communication mechanisms, such as services and content providers…"* (manifest-element doc, verified). No exit path: *"Existing apps can't remove this value, as migrating off a shared user ID isn't supported."*
- Same-signing-key required; what it shares is a Linux UID and *"each other's data"* — not a shared folder in Documents, and no doc says it grants shared-folder access, exempts an app from scoped storage, or confers another app's SAF URI grant. Each app would still need its own picker pick + `takePersistableUriPermission` (DocumentsContract doc, verified: *"All client apps must hold a valid URI permission grant…"*).
- Install/update coupling: a certificate/manifest mismatch in one member fails the other member's install/update (`INSTALL_FAILED_SHARED_USER_INCOMPATIBLE`); changing the UID on a released app fails updates (`INSTALL_FAILED_UID_CHANGED`), fixable only by uninstall + reinstall (data loss). (Verified-secondary — secondary sources, not official-doc-verified; untested on-device here.)
- `targetSandboxVersion=2` forbids UID sharing (manifest doc, verified).
- **Verdict OUT:** deprecated with explicit removal risk, irreversible once shipped, signing-fragile across 5+ apps, does not itself grant shared-folder access.

### 2.6 Mechanism 6 — MediaStore / Downloads: OUT (verified)

- A `.gguf` is plausibly creatable in `MediaStore.Downloads` via `ContentResolver.insert` with `application/octet-stream` (the collection is defined by location, not an extension allow-list) — **assumed/untested for `.gguf` specifically**; no doc names `.gguf`, no device test.
- **Decisive blocker (verified):** *"If your app wants to access a file within the `MediaStore.Downloads` collection that your app didn't create, you must use the Storage Access Framework."* And the "access other apps' media files" list is exhaustive: `MediaStore.Images`, `MediaStore.Video`, `MediaStore.Audio` — Downloads is excluded. Corroborated by Commonsware (secondary): *"You cannot access other apps' downloads via `MediaStore.Downloads`, even with `READ_EXTERNAL_STORAGE` permission."*
- Files survive the creator's uninstall (verified) — but that does not save it: cross-app readability is the point, and it is explicitly forbidden except through SAF, which brings you back to v1 with a worse folder. MediaStore.Downloads also maps only to `Download/`, so it cannot place files in `Documents/.Sovereign_GGUFs`.
- llama.cpp loading from a MediaStore fd is **assumed/untested** and moot.
- **Verdict OUT.**

### 2.7 Mechanism 7 — others (verified)

- **7a `EXTRA_INITIAL_URI` → `Documents/.Sovereign_GGUFs`: IN as a UX aid only, OUT as an access mechanism.** Verified: *"Sets the desired initial location visible to user when file chooser is shown… The initial location is system specific if this extra is missing or document navigator failed to locate the desired initial location"* (DocumentsContract doc). It is a display hint only — grants nothing, does not force the user to pick that folder, does not validate siblings picked the same folder. Construction of the URI (`DocumentsContract.buildDocumentUri` with `primary%3ADocuments%2F.Sovereign_GGUFs`) is **assumed/untested**, as is picker behaviour when the folder does not yet exist. Recommend adding it to the v1 spec as a SHOULD, with a device leg to confirm the exact URI and the not-yet-created-folder case.
- **7b `Android/data/llama.cpp/models/`: OUT, decisively** — see §1.
- **7c StorageManager / StorageVolume: OUT as sharing.** Verified: it is volume discovery, not a grant — *"Applications willing to read or write to this storage volume needs to get a permission from the user first"* via `createAccessIntent` (deprecated API 29, *"Callers should migrate to using `Intent.ACTION_OPEN_DOCUMENT_TREE` instead"*) or `createOpenDocumentTreeIntent()` (builds an `ACTION_OPEN_DOCUMENT_TREE` intent — the same SAF flow with the same API-30+ restrictions). IN only for enumerating volumes / free-space checks.
- **7d `getExternalFilesDir` via symlink / well-known path: OUT.** Verified target rule: *"On Android 11, apps can no longer access files in any other app's dedicated, app-specific directory within external storage."* A symlink or hard-coded path still resolves to app A's app-specific directory — the exact thing forbidden. (Symlink-resolution semantics specifically: assumed/untested; the verdict does not depend on it.) App-specific external files are also removed on uninstall (secondary/assumed for the deletion claim).
- **7e Cross-profile / DevicePolicy / CompanionDevice: OUT.** Work profiles have separate storage — *"a file URI that is valid on one profile is not valid on the other"* (managed-profiles doc, verified); DevicePolicy requires an IT-admin-managed device; CompanionDevice is a BLE/USB/Wi-Fi pairing API with no doc linking it to shared file storage (untested/assumed-out).

## 3. RANKED RECOMMENDATION

### #1 — Hardened status quo (mechanism 1 + §7a): adopt

**The global path already exists: `Documents/.Sovereign_GGUFs`, one folder, each model downloaded once, every app holding its own persisted SAF grant to the same folder.** No new platform mechanism is needed. What Glenn's "global" goal actually requires is hardening the v1 design so the "same folder" property is robust and the failure modes in §2.1 are closed. This wins because: it is verified working today; it has no new dependencies and no fleet-wide blast radius (each app fails and self-repairs independently); it carries no Play risk (SAF is the privacy-friendly practice Play wants); it has no signing precondition; and the remaining work is small, in-app, and per-repo.

**Build (in priority order):**
1. **Convergence hint (§7a):** every app passes `DocumentsContract.EXTRA_INITIAL_URI` pointing at `Documents/.Sovereign_GGUFs` when launching the tree picker, so the user is nudged to the same folder in every app. Spec change: add as a SHOULD to SPEC.md. (Device leg T1 confirms the exact URI and the not-yet-created-folder case.)
2. **Rename-resilient folder resolution:** at setup, store the `.Sovereign_GGUFs` folder's document ID (not just the parent tree URI); resolve by ID, falling back to name lookup + adopt. Closes the rename/move failure mode — the sharpest status-quo bug found (a rename today silently orphans the models into a second empty folder).
3. **Grant-recovery on startup:** on launch, if the stored tree URI is gone but `getPersistedUriPermissions()` still lists the grant, recover it instead of re-prompting (covers the data-clear case *if* the system grant survives — device leg T2 settles whether it does).
4. **`models.json` conflict hardening:** keep temp+rename atomic publish and merge-on-read; add a single-writer convention (the app that downloads a model writes the entry; others merge on read) and a rescan-rebuild path so a lost entry is metadata, never a lost model. A cross-process lock is not available in SAF — do not pretend otherwise.
5. **Deletion guard (DECIDED — Glenn, 7 Dec 2026 ~16:13 CST, decision 3):** lease/refcount record in `models.json` (SPEC D13). Each app writes a lightweight lease entry (`package`, `file`, `last_open`) on model open and refreshes it on every open. A live lease blocks silent deletion — the deleting app prompts, naming the file and the leasing app. Stale-lease rule (spec value): a lease is stale after the model has not been opened in 30 days (covers apps opened monthly; abandoned leases from crashed/uninstalled apps do not block forever; Glenn can change the number). Only-copy rule: do not delete a model that is the only copy of a catalog entry without explicit confirmation naming the file. The 30-day spec value is recorded in SPEC.md D13 with its reasoning.
6. **Onboarding copy (already in SPEC §10, implement per app):** name the canonical folder in every app's first-run screen so the user picks the same parent; the adopt-on-pick step already handles "folder already set up by another Sovereign app" — no cross-app signalling is needed for that.

### #2 — URI-permission sharing (mechanism 2): runner-up, phase 2 — why it loses (for now)

It is the only alternative that removes the per-app picker without adding a host dependency or a Play risk, and its API path is verified against AOSP master. It loses to #1 **for now** because: it still needs one app to pick first and a sharing trigger/channel, plus a picker fallback when no sibling holds a grant — so the picker is not eliminated, only reduced; two items are untested and load-bearing (C1: `ExternalStorageProvider`'s `grantUriPermissions` manifest value; C5: receiver data-clear survival); it has no OS-level sibling allowlist (any holder can re-grant onward to any package and revoke other holders' grants — the sibling list is enforced in app code only); and sharing the picked tree URI shares the whole Documents tree unless the child-folder grant (C7, untested) works. **Adopt as a phase-2 optimisation once device legs T3–T6 (see §5) prove C1, C5, C6, and C7.** If those pass, mechanism 2 becomes the recommended upgrade: first-installed Sovereign app picks once, later apps receive the grant silently (with the picker as fallback), and the per-app pick flows disappear.

### #3 — Host/provider app (mechanism 3): fallback only

Viable if SAF-per-app ever proves unworkable in practice. Not recommended as v1: fleet-wide single point of failure, unverified mmap double-hop, signing-certificate precondition (one shared cert or `knownSigner` design, unverified against Glenn's keys), host-missing/host-killed/host-grant-revoked failure modes with no sibling self-repair. Revisit only with Moto G proof of the mmap hop, a confirmed signing design, and a specified host-missing fallback (per-app SAF re-pick).

### Rejected, with the one-line reason each

- `MANAGE_EXTERNAL_STORAGE` in every app: Play rejects it for every app except a genuine file manager (§2.4). Host-only MES via the genuine Sovereign File Manager is the only defensible MES shape — and only with the GGUF-host use disclosed in the declaration.
- `sharedUserId`: deprecated since API 29, removal risk, irreversible, does not grant shared-folder access (§2.5).
- MediaStore/Downloads: cross-app reads of another app's Downloads file are explicitly forbidden except through SAF (§2.6).
- `Android/data/llama.cpp/models/`: every documented route is closed on API 30+ (§1, §2.7-7b).
- StorageManager, symlinks to app-specific dirs, cross-profile/DevicePolicy/CompanionDevice: no sharing mechanism exists in any of them (§2.7).

## 4. Migration path from the current per-app Documents grants

**Good news: there is almost no migration.** The folder stays `Documents/.Sovereign_GGUFs`; every app's existing persisted grant stays valid; models on disk do not move. The hardened status quo is additive:

| What | Change | Effect on existing installs |
|---|---|---|
| Canonical folder | None — stays `Documents/.Sovereign_GGUFs` | Nothing moves; no re-download |
| Existing persisted grants | None — each app keeps its grant | No re-pick |
| `EXTRA_INITIAL_URI` hint | Add to the picker launch in each app | Only affects future picks; existing grants untouched |
| Folder document-ID storage | Store at next setup/re-pick; resolve by ID with name fallback | Existing installs adopt the stored ID on next grant check; no user action |
| Grant-recovery on startup | Add `getPersistedUriPermissions()` check | Silently recovers data-clear cases if the system grant survives (device leg T2 decides) |
| `models.json` hardening | Single-writer convention + rescan-rebuild | No format change; old entries remain readable (forward-compatible, unknown fields ignored) |
| Deletion guard / leases | Lease entries in `models.json` (additive fields) — DECIDED 7 Dec 2026, 30-day stale lease (SPEC D13) | Old clients ignore the new fields; guard activates as apps update |
| Root-folder installs (PR #40 era) | Already handled: MemoirForge PR #41's reverse migration moves root `.Sovereign_GGUFs` back to Documents with SHA-256 verification | Any install that adopted the root folder migrates automatically on next launch; no user action |
| Apps that picked a *different* parent | One-time "move to canonical folder" prompt (copy + verify + delete original, same pattern as SPEC §9 migration) | User-tapped, once; models are never re-downloaded |

**What does NOT change:** the SAF-only rule (D3), fd-path loading (D5), SHA-256 before first load (D4), `models.json` schema (D7), the folder name (D1). **What changes in SPEC.md:** add the `EXTRA_INITIAL_URI` SHOULD, the document-ID resolution rule, the grant-recovery rule, the single-writer convention, and the deletion-guard rule; record mechanism 2 as the phase-2 upgrade (gated on device legs T3–T6) and mechanism 3 as the fallback (gated on §2.3 conditions). The spec's §14 rejected-alternatives list should gain the verdicts from §2.5–§2.7 (sharedUserId, MediaStore, StorageManager, symlinks) so the next reader does not re-litigate them.

## 5. What each repo must change (or explicitly nothing)

All changes are small and per-repo; no repo needs a new mechanism. (File paths are the spec's §12 references — verify live per repo before building; MemoirForge paths are verified from its clone.)

- **MemoirForge** (`SharedGgufStore.kt`, `PersonaSettingsScreen.kt`): add the `EXTRA_INITIAL_URI` hint; store the folder document ID at setup and resolve by ID; add startup grant-recovery via `getPersistedUriPermissions()`; add the deletion guard/lease. Nothing else.
- **HuntingDog** (`core/ai/GgufModelStore.kt`, `HoundMindSoulSettings.kt` / `HoundOrbSheet.kt`): same four changes. Nothing else.
- **LexiForge** (`ModelCatalog` + `ModelDownloadManager`, Settings sheet): same four changes. Nothing else.
- **IndiOSINT** (Kotlin store + picker UI; native loader already on the fd path): same four changes. Nothing else.
- **Recovery-for-All** (Flutter/Dart `shared_gguf_store_service.dart` + platform channel for the SAF grant + fd path): same four changes, implemented in Dart + the platform channel. Nothing else.
- **StoryWeaver** (WO-005/WO-007 area, shared store + `NarrationEngine`): same four changes. Nothing else — and note StoryWeaver's WO-005 was built with the root path during the 21:14 lock; it has already been corrected to Documents (22:13 reversal) — verify live before building that no root-path reference survives.
- **Tagger:** nothing — adopts the spec unchanged when it gains an on-device local model (verify live main first; its clone shows blueprints only, no GGUF code).
- **Sovereign File Manager:** nothing for the recommended design. *Only* if Glenn later chooses the host-only MES shape: the file manager would need a genuine general file-management core purpose (already its purpose), a Play Permissions Declaration Form disclosing the GGUF-host use, and the §2.3 provider + contract + locking — a separate design, not part of this recommendation.
- **All other repos (Atlas Engine, Vision Engine, Toxic Creationz, Pathfinder God, Metro-IntelliTrip, Call-Dad, SVTC, etc.):** nothing — they have no GGUF store code (verified by code search 6 Dec: GGUF hits exist only in LexiForge, Recovery-for-All, MemoirForge, HuntingDog, IndiOSINT, plus docs-only mentions in Tagger, Pathfinder God, and Mantle).

## 6. Device tests needed on the Moto G (exact tests, exact proof)

Primary tests — these gate the recommendation's phase 2 and two of its hardening items. All are app-side tests run on the Moto G 2025 (Android 16); no CI can run them.

- **T1 — `EXTRA_INITIAL_URI` convergence (gates §3 item 1):** App A launches `ACTION_OPEN_DOCUMENT_TREE` with `EXTRA_INITIAL_URI` = the `Documents/.Sovereign_GGUFs` document URI. Prove: (a) the picker opens at that folder when it exists; (b) what the picker does when the folder does not exist yet (fallback location?); (c) the exact document-ID string to construct (`primary%3ADocuments%2F.Sovereign_GGUFs` is assumed — confirm or correct it).
- **T2 — Grant survival after data-clear (gates §3 item 3):** App A picks Documents and takes the persistable grant; then Settings → Clear data on A. Prove: does `getPersistedUriPermissions()` still list the grant, and can A re-open the folder without a re-pick?
- **T3 — C1: cross-app grant (gates mechanism 2):** App A picks Documents, then `grantUriPermission(pkgB, treeUri, READ|WRITE|PERSISTABLE)`; app B calls `takePersistableUriPermission`. Prove: does it succeed, or throw `SecurityException` (i.e. does `ExternalStorageProvider` allow granting)?
- **T4 — C5: shared-grant survival after receiver data-clear (gates mechanism 2):** B takes the shared grant (T3), then Settings → Clear data on B. Prove: does B's system-side grant survive, and can B re-open the folder without a re-grant or re-pick?
- **T5 — C6: revocation cascade (gates mechanism 2):** A releases its own grant (app-side release + any user-facing revoke path found). Prove: does B keep access?
- **T6 — C7: child-folder grant (gates mechanism 2):** A grants the `.Sovereign_GGUFs` child document URI instead of the Documents tree URI. Prove: does B get folder-only access (and not the whole Documents tree)?
- **T7 — Rename resilience (validates §3 item 2):** rename `.Sovereign_GGUFs` via the Files app. Prove: the app creates a second empty folder (the failure mode), then prove the document-ID fix resolves the renamed folder instead.
- **T8 — Provider-fd mmap load (gates mechanism 3 fallback ONLY — skip unless the fallback is pursued):** load a 0.8B model through a provider fd (`/proc/self/fd` → llama.cpp), confirm mmap (not full-read) load, confirm no cache copy, confirm behaviour after the host process is killed while the model is mapped; plus whether a sibling query wakes a force-stopped host.

## 7. Open decisions for Glenn

1. **Adopt the hardened status quo (§3) as the global design?** The recommendation is yes — it is the only option that is verified working today with no new dependency and no Play risk. If yes, the SPEC.md updates in §4 and the per-repo changes in §5 are the build list.
2. **Approve mechanism 2 as phase 2, gated on device legs T3–T6?** If the Moto G tests prove C1, C5, C6, and C7, URI-sharing removes the per-app picker for later-installed apps. If any leg fails, mechanism 2 stays off the table and the hardened status quo stands alone.
3. **Deletion-guard policy: DECIDED — lease/refcount record in `models.json`** (Glenn, 7 Dec 2026 ~16:13 CST). Lease on model open, 30-day stale lease, live lease blocks silent deletion with a prompt naming the file and the leasing app, only-copy confirmation. Warning-only guard rejected by Glenn's pick. Spec: SPEC.md D13.
4. **Signing certificates (only matters for the provider fallback):** do all apps share one signing certificate, or distinct Play App Signing keys per app? Decides `signature` vs `signature|knownSigner` if mechanism 3 is ever pursued. Verify in Play Console / keystore inventory, not in code.
5. **File Manager as MES host (only if ever pursued):** is the Sovereign File Manager's core purpose genuinely general file management, prominently described, with the GGUF-host use disclosed in a Play declaration? If not, the MES shape is off the table entirely.
6. **Root, finally closed?** This design assumes Documents is canonical (22:13 CST reversal) and treats the root path as unobtainable via SAF (verified). If Glenn wants the root path revisited, the only routes are a host app holding MES (file manager only, §2.4) or sideload-only distribution — both need an explicit decision, not a storage change.

## 8. Evidence ledger (status of every claim)

- **Verified (live doc or AOSP code read this pass):** SAF access restrictions (root/Download/`Android/data/`); persisted grants survive reboots; files remain after uninstall; `grantUriPermission` carries the persistable flag (AOSP `UriGrantsManagerService` / `UriPermission`); receiver can take + persist (AOSP + `AppFunctionUriGrant` doc); no same-signing-key requirement for URI grants; grant survives granter uninstall (AOSP); 512-grant cap; provider must be exported + `signature`/`knownSigner` mechanics; `FileProvider` needs a `java.io.File`; MES OS grant + Play policy + permitted uses + declaration + removal consequence; `sharedUserId` deprecation + no-exit + sandbox-2 ban; MediaStore cross-app Downloads block; `EXTRA_INITIAL_URI` is a display hint only; StorageManager is volume discovery; cross-profile storage separation; shipped MemoirForge store code (grant/adopt/index/fd-load behaviour); spec v1 contents; clone HEADs (MemoirForge `fb61131`, HuntingDog `fc108c1`, LexiForge `0a57ee4`, StoryWeaver `8eab380`).
- **Assumed (reasoned from verified docs/code, not device-tested):** grant dropped on reinstall; rename/move failure mode and its document-ID fix; `models.json` last-writer-wins race; deletion behaviour (fd stays valid after unlink; no refcounting); granter data-clear leaves sibling grant intact; sideloaded MES bypasses the Play gate (verified-by-scope, not by explicit sentence); `.gguf` insert into `MediaStore.Downloads` with `application/octet-stream`; `EXTRA_INITIAL_URI` document-ID string; symlink-resolution semantics under scoped storage; app-specific external files deleted on uninstall; provider `onCreate()` crash propagation; host-update contract-coupling consequences.
- **Untested (needs a device leg — see §6):** C1 (provider `grantUriPermissions` value); C5 (receiver data-clear survival); C6 (revocation cascade); C7 (child-folder grant); T1 (initial-URI exact string + not-yet-created-folder behaviour); T2 (grant survival after own data-clear); T7 (rename behaviour + document-ID fix); T8 (provider-fd mmap load, host-killed behaviour, force-stopped host wake); sharedUserId install/update coupling on-device; custom-permission install-order behaviour; Play reviewer outcome for a disclosed GGUF-host MES use; whether the user-facing revoke UI exists for SAF grants in Settings.

## 9. Sources

- https://developer.android.com/training/data-storage/shared/documents-files (SAF guide — access restrictions, persist permissions, `EXTRA_INITIAL_URI`)
- https://developer.android.com/reference/android/content/ContentResolver (take/get persisted URI permissions)
- https://developer.android.com/reference/kotlin/android/content/Context (grantUriPermission)
- https://android.googlesource.com/platform/frameworks/base/+/master/services/core/java/com/android/server/uri/UriGrantsManagerService.java (AOSP master — grant/take/revoke/remove/persist paths)
- https://chromium.googlesource.com/android_tools/+/9e9b6169a098bc19986e44fbbf65e4c29031e4bd/sdk/sources/android-22/com/android/server/am/UriPermission.java (`grantModes`, persistable flags)
- https://developer.android.com/reference/kotlin/android/app/appfunctions/AppFunctionUriGrant.html (persistable grants via Intent)
- https://developer.android.com/guide/topics/providers/content-providers, https://developer.android.com/guide/topics/providers/content-provider-creating, https://developer.android.com/guide/topics/manifest/provider-element, https://developer.android.com/guide/topics/manifest/permission-element, https://developer.android.com/reference/android/content/ContentProvider.html, https://developer.android.com/reference/androidx/core/content/FileProvider.html (provider pattern)
- https://developer.android.com/training/package-visibility/declaring (`<queries>`)
- https://developer.android.com/training/data-storage/manage-all-files (MES OS mechanism)
- https://support.google.com/googleplay/android-developer/answer/9956427 (Play all-files-access policy)
- https://developer.android.com/guide/topics/manifest/manifest-element (`sharedUserId` deprecation)
- https://developer.android.com/reference/android/provider/DocumentsContract ("All client apps must hold a valid URI permission grant…")
- https://developer.android.com/training/data-storage/shared/media (MediaStore — other apps' Downloads require SAF)
- https://developer.android.com/about/versions/11/privacy/storage (Android 11 scoped storage — other apps' app-specific dirs)
- https://developer.android.com/reference/android/os/storage/StorageVolume (volume discovery; `createAccessIntent` deprecated API 29)
- https://developer.android.com/work/managed-profiles (cross-profile storage separation)
- https://pub.dev/documentation/llamadart/latest/llamadart/LlamaEngine/setModelFromFileDescriptor.html (provider-fd / pipe limitation for llama.cpp loading)
- `~/workspace/shared-gguf-store/SPEC.md` (v1)
- Shipped code (read-only): `~/workspace/repos/Sovereign-MemoirForge/android/app/src/main/kotlin/com/sovereign/memoirforge/ai/SharedGgufStore.kt`
- Secondary sources (labelled assumed in the text): http://nirajkharel.com.np/posts/provider-grant-escalation/ (uninstall drops grantee grants); https://commonsware.com/blog/2020/01/11/scoped-storage-stories-diabolical-details-downloads.html (other apps' Downloads); https://www.itechguides.com/understanding-shareduserid-in-android-usage-implementation-and-migration/, http://rottenwifi.com/understanding-shareduserid-in-android-legacy-usage-risks-and-migration/ (sharedUserId install coupling)
