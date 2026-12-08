## KG-2 + KG-5 — cycle-precheck visited-node budget (fail-closed) + O(1) edge dedup

Builds the Offline KG / Sensors audit's KG-2 (MEDIUM) and KG-5 (LOW) as written. Base is `main` 880fc58. No open D-item dependency (decision-retriage row 0.17: BUILDABLE).

### KG-2 — fail-closed visited-node budget

- `wouldCreateDescentCycleLocked` (`SovereignGraphEngine.kt`, ex-`:938`) is now bounded by **distinct nodes visited**, not depth: `MAX_CYCLE_PRECHECK_VISITED_NODES = 100_000` (`internal companion object`), injectable per-engine via the `cyclePrecheckBudget` constructor parameter (default = the constant; all existing call sites still use the no-arg constructor).
- On budget exhaustion the precheck **fails closed**: it returns `true`, so the edge is rejected at admission (`applyLocked`), at startup replay, and at mesh-ingress rebuild (`migrateIdentityLocked`) — and it fires the new `onCyclePrecheckBudgetExhausted(sourceId, targetId, visitedNodes)` hook. The precheck runs **before** the mutation it guards, so a fail-closed rejection leaves the graph untouched (no partial mutation).
- Deliberately NOT a depth cap: a depth cap would silently admit distant cycles. The audit's acceptance is preserved — distant-cycle admission behaviour is unchanged (still rejected).
- **Budget value — Glenn's call:** the audit specifies no number (only the 10k-node acceptance fixture). 100_000 was chosen as 10x that fixture: far above any plausible family graph, small enough that the walk still terminates in milliseconds under `lock`. It is a single named constant; the fail-closed mechanism does not depend on its value. Tune it freely.
- Logging note: the engine carries no Android imports (it must stay plain-JVM-testable), so it cannot log to logcat itself. The hook is the log point — the app layer wires it to its logger in one line. The rejection itself happens with or without a listener.

### KG-5 — O(1) dedup lookup in `upsertEdgeLocked`

- The linear `indexOfFirst` scan over the source's whole edge list per insert (O(E x degree) on replay) is replaced by three keyed indexes, all guarded by the engine `lock`:
  - `edgeIdIndex: edgeId -> edge` (non-blank edgeIds only),
  - `semanticEdgeIndex: EdgeSemanticKey(source, target, type, parentalRole, admissionNotes) -> [edges]` (usually one; citation/audit compatibility still checked per candidate),
  - `edgePositionIndex: edgeId -> EdgePosition` (slot in both edge views, so a dedup merge replaces in place instead of re-scanning either bucket).
- **Same match rule, same winner:** same non-blank edgeId (scoped to the source bucket, as the old scan was), or the same semantic key with compatible citations/audit hash when semantic dedup applies. When both kinds match, the earliest in adjacency order wins — exactly what the old `indexOfFirst` returned. Merge enrichment is byte-identical to the old code (union of record keys, blank provenance fields filled in).
- Indexes are maintained at **every** mutation site: upsert (insert/merge, incl. semantic re-keying when an edgeId-match merge changes role/notes), `pruneLocked` (unindex + rebuild shifted positions), `zeroize`, the `replayLedger` clear, and the `migrateIdentityLocked` rebuild. Every positional read is verified against the entry it points at and falls back to a scan on mismatch, so a stale entry can only cost time, never correctness.
- One corner is strictly *more* correct than before (not less): the old mirror-view update matched the target bucket by first blank `edgeId` when the edgeId was blank, which could replace the wrong edge; the new code replaces the actual edge by verified position.

### Deliberately NOT changed

- Graph traversal order (adjacency/ancestry lists stay the source of truth for all reads; insertion order preserved).
- Edge semantics (match rule, merge enrichment, `SUCCEEDED_BY` never deduping semantically, citation-incompatible semantic duplicates staying separate).
- No other production code touched; no workflow files touched; no changes outside the graph engine's cycle-precheck + upsert path.

### Tests

New `SovereignGraphEngineCycleBudgetDedupTest` (plain JVM, no device/Robolectric):
- KG-2: precheck terminates within budget on a 10k-node chain (finds the distant cycle; the closing edge is still rejected); budget exhaustion on a 500-node chain with a 100-node budget fails closed (returns `true` where the true answer is `false`, hook fires once with 101 visited nodes, edge rejected, graph untouched); control test proves the same edge is admitted with the default budget.
- KG-5: double upsert of one edgeId = one edge; semantic duplicate merges record keys; citation-incompatible duplicates stay separate; `SUCCEEDED_BY` never dedups semantically; role-changing edgeId merge re-keys the semantic lookup; 10k-edge replay + 10k-edge re-replay (all dedup hits) each complete within a 10s bound with the edge count unmoved; prune + `zeroize` keep the indexes consistent (re-admission works, still dedups).

### Verification — CI-only

No Android SDK / Java / Gradle on this VM, so nothing was compiled or run locally — **no local build/test success is claimed**. Verification is CI-only (`testDebugUnitTest` + `assembleDebug` on this PR). The code was reviewed against the neighbouring code for compile-first-time (imports, existing structures, no new Android imports in the engine).

### Files

- `android/app/src/main/java/com/sovereign/mantle/graph/SovereignGraphEngine.kt` (+321/−30)
- `android/app/src/test/java/com/sovereign/mantle/graph/SovereignGraphEngineCycleBudgetDedupTest.kt` (new, 9 tests)
