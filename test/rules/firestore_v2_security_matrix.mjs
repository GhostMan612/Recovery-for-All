// test/rules/firestore_v2_security_matrix.mjs
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import { doc, getDoc, setDoc, updateDoc, deleteDoc } from 'firebase/firestore';

// --- Harness boot (N5/N6): validate FIRESTORE_EMULATOR_HOST, then probe
// the emulator before any test runs. Without the probe, a dead emulator
// makes every deny-case print PASS: assertFails counts ANY rejection as
// a pass, so a connection error would look like a rule denial. Any HTTP
// response counts as reachable (the emulator root does not serve a 200).
// The probe waits at most PROBE_TIMEOUT_MS; a hung connection used to
// hang until CI's job timeout.
const PROBE_TIMEOUT_MS = 5000;

function parseEmulatorHost(raw) {
  const value = raw ?? '127.0.0.1:8088';
  const parts = value.split(':');
  if (parts.length !== 2) {
    return { error: `expected exactly one ':' separating host and port, got ${parts.length - 1} in "${value}"` };
  }
  const [host, portText] = parts;
  if (host === '') {
    return { error: `empty host in "${value}"` };
  }
  if (!/^\d+$/.test(portText)) {
    return { error: `port "${portText}" is not an integer in "${value}"` };
  }
  const port = Number(portText);
  if (port < 1 || port > 65535) {
    return { error: `port ${port} is out of range (1-65535) in "${value}"` };
  }
  return { host, port };
}

const parsedHost = parseEmulatorHost(process.env.FIRESTORE_EMULATOR_HOST);
if (parsedHost.error) {
  console.error(`[TEST RUNNER] Invalid FIRESTORE_EMULATOR_HOST: ${parsedHost.error}`);
  console.error('[TEST RUNNER] Usage: FIRESTORE_EMULATOR_HOST=<host>:<port> (e.g. 127.0.0.1:8088)');
  process.exit(2);
}
const { host, port } = parsedHost;

try {
  // Any HTTP response counts as reachable; do not require a 200.
  await fetch(`http://${host}:${port}/`, { signal: AbortSignal.timeout(PROBE_TIMEOUT_MS) });
} catch (err) {
  const timedOut = err.name === 'TimeoutError' || err.name === 'AbortError';
  const detail = timedOut ? `no response within ${PROBE_TIMEOUT_MS} ms` : (err.cause?.message ?? err.message);
  console.error(`[TEST RUNNER] Firestore emulator not reachable at ${host}:${port} (${detail}).`);
  console.error('[TEST RUNNER] Start the emulator first (e.g. firebase emulators:start --only firestore) and retry.');
  process.exit(1);
}

console.log(`[TEST RUNNER] Connecting to Firestore Emulator at ${host}:${port}...`);

// Resolve relative to this committed test file, not the caller's cwd.
const rulesPath = resolve(dirname(fileURLToPath(import.meta.url)),
    '../../firestore/firestore_v2.rules');
const rules = readFileSync(rulesPath, 'utf8');

const testEnv = await initializeTestEnvironment({
  projectId: 'recovery-for-all-c2ee8',
  firestore: {
    rules,
    host,
    port
  }
});

let passed = 0;
let failed = 0;

// Per-test timeout (P-RT-8 / RT-D2): a hung emulator call used to hang
// the whole job until CI's 45-minute job timeout. Each test now races
// its body against this timeout and FAILS fast instead of hanging.
// 30 s is far above a healthy emulator round-trip (ms); override with
// RFA_RULES_TEST_TIMEOUT_MS on a slow host, never below a few seconds.
const TEST_TIMEOUT_MS = Number(process.env.RFA_RULES_TEST_TIMEOUT_MS ?? 30_000);

function timeoutReject(ms) {
  return new Promise((_, reject) => {
    setTimeout(
      () => reject(new Error(
        `test timed out after ${ms} ms (emulator hung or unreachable mid-suite)`,
      )),
      ms,
    );
  });
}

async function runTest(name, fn) {
  try {
    await Promise.race([fn(), timeoutReject(TEST_TIMEOUT_MS)]);
    console.log(`  ✓ PASS: ${name}`);
    passed++;
  } catch (err) {
    console.error(`  ✗ FAIL: ${name}`);
    console.error(`    Error: ${err.message}`);
    failed++;
  }
}

// try/finally (N8-half): the two withSecurityRulesDisabled seed blocks
// below run outside runTest, so a throw there used to skip
// testEnv.cleanup() and leak emulator state into the next run. The body
// is intentionally not re-indented, to keep this diff reviewable.
try {
console.log('\n--- EXECUTING ACTUAL EMULATOR SECURITY TEST MATRIX ---');

// 1. Owner can create a valid post
await runTest('Owner can create a valid post', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_1');
  await assertSucceeds(setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice In Recovery',
    body: 'One day at a time. Clean today.',
    createdAt: Date.now(),
    status: 'visible',
    kind: 'text',
    needsSupport: false
  }));
});

// 2. Forged owner UID is denied
await runTest('Forged owner UID is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const postRef = doc(mallory.firestore(), 'circle_v2/post_forged');
  await assertFails(setDoc(postRef, {
    ownerUid: 'alice_123', // Forging alice's uid
    authorAlias: 'Mallory Impersonator',
    body: 'Forged post body',
    createdAt: Date.now(),
    status: 'visible'
  }));
});

// 3. Unauthenticated post creation is denied
await runTest('Unauthenticated post creation is denied', async () => {
  const unauth = testEnv.unauthenticatedContext();
  const postRef = doc(unauth.firestore(), 'circle_v2/post_unauth');
  await assertFails(setDoc(postRef, {
    ownerUid: 'anon',
    authorAlias: 'Anon',
    body: 'Anonymous body',
    createdAt: Date.now(),
    status: 'visible'
  }));
});

// 4. Invalid post payloads are denied (body > 480 chars, invalid status, forbidden fields)
await runTest('Invalid post payload (body > 480 chars) is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_too_long');
  await assertFails(setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice',
    body: 'A'.repeat(481),
    createdAt: Date.now(),
    status: 'visible'
  }));
});

await runTest('Invalid post payload (status != visible) is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_hidden');
  await assertFails(setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice',
    body: 'Testing status injection',
    createdAt: Date.now(),
    status: 'approved' // Bypassing moderation queue
  }));
});

await runTest('Invalid post payload (unauthorized extra fields) is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_extra_fields');
  await assertFails(setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice',
    body: 'Testing unauthorized field injection',
    createdAt: Date.now(),
    status: 'visible',
    isAdmin: true // Forbidden field
  }));
});

// 5. Non-owner update/delete is denied
await runTest('Non-owner update is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const postRef = doc(bob.firestore(), 'circle_v2/post_1');
  await assertFails(updateDoc(postRef, {
    body: 'Tampered by Bob'
  }));
});

await runTest('Owner post update is denied (posts are immutable)', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_1');
  await assertFails(updateDoc(postRef, {
    body: 'Alice attempting edit'
  }));
});

await runTest('Non-owner deletion is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const postRef = doc(bob.firestore(), 'circle_v2/post_1');
  await assertFails(deleteDoc(postRef));
});

// 6. Owner deletion works
await runTest('Owner deletion works', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_1');
  await assertSucceeds(deleteDoc(postRef));
});

// 7. Reaction spoofing and duplicate/inflated reactions are denied
// First recreate post_target by alice for reaction testing
await testEnv.withSecurityRulesDisabled(async (ctx) => {
  const postRef = doc(ctx.firestore(), 'circle_v2/post_reaction_target');
  await setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice',
    body: 'Target for reactions',
    createdAt: Date.now(),
    status: 'visible'
  });
});

await runTest('Authenticated user can add valid reaction with matching docId and kind', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reactionRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reactions/bob_456_strength');
  await assertSucceeds(setDoc(reactionRef, {
    actorUid: 'bob_456',
    kind: 'strength',
    createdAt: Date.now()
  }));
});

await runTest('Reaction spoofing (actorUid != request.auth.uid) is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const reactionRef = doc(mallory.firestore(), 'circle_v2/post_reaction_target/reactions/alice_123_proud');
  await assertFails(setDoc(reactionRef, {
    actorUid: 'alice_123',
    kind: 'proud',
    createdAt: Date.now()
  }));
});

await runTest('Reaction spoofing (docId does not match actorUid_kind) is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reactionRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reactions/random_doc_id');
  await assertFails(setDoc(reactionRef, {
    actorUid: 'bob_456',
    kind: 'strength',
    createdAt: Date.now()
  }));
});

await runTest('Disallowed reaction kind (e.g. "dislike" or "laugh") is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reactionRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reactions/bob_456_dislike');
  await assertFails(setDoc(reactionRef, {
    actorUid: 'bob_456',
    kind: 'dislike',
    createdAt: Date.now()
  }));
});

await runTest('Reaction modification/counter inflation is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reactionRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reactions/bob_456_strength');
  await assertFails(updateDoc(reactionRef, {
    count: 100 // Counter inflation attempt
  }));
});

await runTest('User can delete their own reaction', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reactionRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reactions/bob_456_strength');
  await assertSucceeds(deleteDoc(reactionRef));
});

// 8. Unauthorized report reads are denied, report filing works with bounded validation
await runTest('Authenticated user can file a valid report', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reportRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertSucceeds(setDoc(reportRef, {
    reporterUid: 'bob_456',
    reasonCode: 'harassment',
    createdAt: Date.now(),
    notes: 'Inappropriate content.'
  }));
});

await runTest('Unauthorized report read by reporter is denied (reports are private)', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reportRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertFails(getDoc(reportRef));
});

await runTest('Unauthorized report read by post author is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const reportRef = doc(alice.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertFails(getDoc(reportRef));
});

await runTest('Report modification or deletion by client is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const reportRef = doc(bob.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertFails(deleteDoc(reportRef));
});

// 9. Legacy v1 content remains readable but immutable
await testEnv.withSecurityRulesDisabled(async (ctx) => {
  const v1Ref = doc(ctx.firestore(), 'community_feeds/v1_archived_post');
  await setDoc(v1Ref, {
    authorAlias: 'LegacyUser',
    body: 'Historic feed item from 2026-08',
    status: 'visible',
    createdAt: 1724500000000
  });
});

await runTest('Legacy v1 feed item is readable by authenticated user', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const v1Ref = doc(alice.firestore(), 'community_feeds/v1_archived_post');
  await assertSucceeds(getDoc(v1Ref));
});

await runTest('Legacy v1 feed creation is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const v1Ref = doc(alice.firestore(), 'community_feeds/v1_new_attempt');
  await assertFails(setDoc(v1Ref, {
    authorAlias: 'Alice',
    body: 'Attempting v1 create',
    createdAt: Date.now(),
    status: 'visible'
  }));
});

await runTest('Legacy v1 feed update is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const v1Ref = doc(alice.firestore(), 'community_feeds/v1_archived_post');
  await assertFails(updateDoc(v1Ref, {
    body: 'Modified legacy post'
  }));
});

await runTest('Legacy v1 feed deletion is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const v1Ref = doc(alice.firestore(), 'community_feeds/v1_archived_post');
  await assertFails(deleteDoc(v1Ref));
});

// 10. Existing care-alert and sponsor-bundle permission boundaries remain intact
await runTest('Care alert creation by caller for their own path succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const alertRef = doc(alice.firestore(), 'care_alerts/alice_123');
  await assertSucceeds(setDoc(alertRef, {
    createdAt: Date.now()
  }));
});

await runTest('Care alert creation for someone else is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const alertRef = doc(mallory.firestore(), 'care_alerts/alice_123');
  await assertFails(setDoc(alertRef, {
    createdAt: Date.now()
  }));
});

await runTest('Care alert read is denied (distress signal privacy)', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const alertRef = doc(alice.firestore(), 'care_alerts/alice_123');
  await assertFails(getDoc(alertRef));
});

// Exercise the exact nested path written by DashboardScreen, not only the parent.
await runTest('Nested care alert can be created by its authenticated owner', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const at = Date.now();
  await assertSucceeds(setDoc(
    doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10001'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered'}
  ));
});

await runTest('Second distinct nested care alert can be created', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const at = Date.now();
  await assertSucceeds(setDoc(
    doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10002'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered'}
  ));
});

await runTest('Nested care alert cannot be forged by another user', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const at = Date.now();
  await assertFails(setDoc(
    doc(mallory.firestore(), 'care_alerts/alice_123/alerts/alert_10003'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered'}
  ));
});

await runTest('Nested care alert requires authentication', async () => {
  const anon = testEnv.unauthenticatedContext();
  const at = Date.now();
  await assertFails(setDoc(
    doc(anon.firestore(), 'care_alerts/alice_123/alerts/alert_10004'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered'}
  ));
});

await runTest('Nested care alert rejects sponsor identifying data', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const at = Date.now();
  await assertFails(setDoc(
    doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10005'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered', sponsorCode: 'SAMPLE_SECRET_PAIRING_CODE'}
  ));
});

await runTest('Nested care alert rejects invalid event type', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const at = Date.now();
  await assertFails(setDoc(
    doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10006'),
    {createdAt: at, triggeredAt: at, type: 'other_event'}
  ));
});

await runTest('Nested care alert rejects invalid document ID', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const at = Date.now();
  await assertFails(setDoc(
    doc(alice.firestore(), 'care_alerts/alice_123/alerts/unbounded_event'),
    {createdAt: at, triggeredAt: at, type: 'sos_triggered'}
  ));
});

await runTest('Nested care alert is unreadable even to its owner', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  await assertFails(getDoc(doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10001')));
});

await runTest('Nested care alert cannot be updated or deleted by owner', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'care_alerts/alice_123/alerts/alert_10001');
  await assertFails(updateDoc(ref, {type: 'other_event'}));
  await assertFails(deleteDoc(ref));
});

await runTest('Sponsor bundle creation by owner succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const bundleRef = doc(alice.firestore(), 'sponsor_bundles/alice_123');
  await assertSucceeds(setDoc(bundleRef, {
    ownerUid: 'alice_123',
    status: 'pending',
    bundle: 'encrypted_payload_hex',
    sponsorCode: 'SPONSOR-99'
  }));
});

await runTest('Sponsor bundle read by owner succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const bundleRef = doc(alice.firestore(), 'sponsor_bundles/alice_123');
  await assertSucceeds(getDoc(bundleRef));
});

await runTest('Sponsor bundle read by unauthorized peer is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const bundleRef = doc(bob.firestore(), 'sponsor_bundles/alice_123');
  await assertFails(getDoc(bundleRef));
});

// 11. Two authenticated identities with identical content create distinct posts without collision
await runTest('Two distinct users can create posts with identical content under their own identities', async () => {
  const alice = testEnv.authenticatedContext('user_alice_777');
  const bob = testEnv.authenticatedContext('user_bob_888');
  const identicalBody = 'Staying strong and clean today!';

  const alicePostRef = doc(alice.firestore(), 'circle_v2/circle_user_alice_777_uuid_aaa');
  await assertSucceeds(setDoc(alicePostRef, {
    ownerUid: 'user_alice_777',
    authorAlias: 'Alice A',
    body: identicalBody,
    createdAt: 1729000000001,
    status: 'visible'
  }));

  const bobPostRef = doc(bob.firestore(), 'circle_v2/circle_user_bob_888_uuid_bbb');
  await assertSucceeds(setDoc(bobPostRef, {
    ownerUid: 'user_bob_888',
    authorAlias: 'Bob B',
    body: identicalBody,
    createdAt: 1729000000002,
    status: 'visible'
  }));
});

// 12. User B cannot overwrite User A's post even with identical content
await runTest('User B is denied attempting to overwrite User A post with identical content', async () => {
  const bob = testEnv.authenticatedContext('user_bob_888');
  const alicePostRef = doc(bob.firestore(), 'circle_v2/circle_user_alice_777_uuid_aaa');
  await assertFails(setDoc(alicePostRef, {
    ownerUid: 'user_alice_777',
    authorAlias: 'Bob B',
    body: 'Staying strong and clean today!',
    createdAt: 1729000000003,
    status: 'visible'
  }));
});

// 13. User B cannot delete User A's post
await runTest('User B is denied deleting User A post', async () => {
  const bob = testEnv.authenticatedContext('user_bob_888');
  const alicePostRef = doc(bob.firestore(), 'circle_v2/circle_user_alice_777_uuid_aaa');
  await assertFails(deleteDoc(alicePostRef));
});

// 14. RP-04 private encrypted delta outbox — path-bound to the caller's uid
const deltaPayload = {
  ownerKeyHash: 'owner-public-key-base64',
  entityType: 'counter',
  deltaEncrypted: 'ENC2_ciphertext_only',
  sequence: 1,
  createdAtMs: 1729000000004
};

await runTest('RP-04 owner can create a ciphertext delta under their own uid', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'syncOutboxes/alice_123/deltas/d1');
  await assertSucceeds(setDoc(ref, deltaPayload));
});

await runTest('RP-04 forged uid path is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const ref = doc(mallory.firestore(), 'syncOutboxes/alice_123/deltas/d_forged');
  await assertFails(setDoc(ref, deltaPayload));
});

await runTest('RP-04 unauthenticated delta write is denied', async () => {
  const unauth = testEnv.unauthenticatedContext();
  const ref = doc(unauth.firestore(), 'syncOutboxes/alice_123/deltas/d_anon');
  await assertFails(setDoc(ref, deltaPayload));
});

await runTest('RP-04 other user cannot read an outbox delta', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const ref = doc(bob.firestore(), 'syncOutboxes/alice_123/deltas/d1');
  await assertFails(getDoc(ref));
});

await runTest('RP-04 owner can read their own delta', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'syncOutboxes/alice_123/deltas/d1');
  await assertSucceeds(getDoc(ref));
});

await runTest('RP-04 delta update and delete are denied (immutable history)', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'syncOutboxes/alice_123/deltas/d1');
  await assertFails(updateDoc(ref, { sequence: 99 }));
  await assertFails(deleteDoc(ref));
});

await runTest('RP-04 oversized ciphertext is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'syncOutboxes/alice_123/deltas/d_big');
  await assertFails(setDoc(ref, {
    ...deltaPayload,
    deltaEncrypted: 'x'.repeat(65537)
  }));
});

// 15. D0-03 — server-issued moderator claim enforcement
await runTest('D0-03 non-moderator cannot update circle_v2 status', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'circle_v2/post_reaction_target');
  await assertFails(updateDoc(ref, {
    status: 'hidden',
    moderatedBy: 'alice_123',
    moderatedAt: Date.now()
  }));
});

await runTest('D0-03 non-moderator cannot read reports', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const ref = doc(bob.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertFails(getDoc(ref));
});

await runTest('D0-03 document payload cannot spoof moderator authority', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const ref = doc(mallory.firestore(), 'circle_v2/post_spoof');
  await assertFails(setDoc(ref, {
    ownerUid: 'mallory_999',
    authorAlias: 'Mallory',
    body: 'spoof attempt',
    createdAt: Date.now(),
    status: 'visible',
    moderator: true
  }));
});

await runTest('D0-03 moderator claim can read reports and hide a post', async () => {
  const mod = testEnv.authenticatedContext('mod_1', { moderator: true });
  const reportRef = doc(mod.firestore(), 'circle_v2/post_reaction_target/reports/bob_456');
  await assertSucceeds(getDoc(reportRef));

  const postRef = doc(mod.firestore(), 'circle_v2/post_reaction_target');
  await assertSucceeds(updateDoc(postRef, {
    status: 'hidden',
    moderatedBy: 'mod_1',
    moderatedAt: Date.now()
  }));
});

await runTest('D0-03 moderator cannot mutate body, ownerUid or authorAlias', async () => {
  const mod = testEnv.authenticatedContext('mod_1', { moderator: true });
  const ref = doc(mod.firestore(), 'circle_v2/post_reaction_target');
  await assertFails(updateDoc(ref, { body: 'rewritten by moderator' }));
  await assertFails(updateDoc(ref, { ownerUid: 'mod_1' }));
  await assertFails(updateDoc(ref, { authorAlias: 'Moderator' }));
});

await runTest('D0-03 moderator cannot write legacy community_feeds', async () => {
  const mod = testEnv.authenticatedContext('mod_1', { moderator: true });
  await assertFails(setDoc(doc(mod.firestore(), 'community_feeds/mod_attempt'), {
    body: 'moderator write',
    status: 'visible'
  }));
  const legacy = doc(mod.firestore(), 'community_feeds/v1_archived_post');
  await assertFails(updateDoc(legacy, { body: 'nope' }));
  await assertFails(deleteDoc(legacy));
});

// 16. M13 — delete by foreign ownerUid is denied even when the document was
// seeded outside the create rule. Seeding with rules disabled isolates the
// DELETE rule: the delete trusts the STORED ownerUid field, so it must fail
// for a caller who is not that owner. The owner-delete control below proves
// the seed actually landed — without it a failed seed would make the denial
// pass vacuously (deleting a missing document is denied too).
await testEnv.withSecurityRulesDisabled(async (ctx) => {
  const postRef = doc(ctx.firestore(), 'circle_v2/post_m13_foreign_owner');
  await setDoc(postRef, {
    ownerUid: 'alice_123',
    authorAlias: 'Alice',
    body: 'Seeded post for M13 delete test',
    createdAt: Date.now(),
    status: 'visible'
  });
});

await runTest('M13 delete by foreign ownerUid is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const postRef = doc(mallory.firestore(), 'circle_v2/post_m13_foreign_owner');
  await assertFails(deleteDoc(postRef));
});

await runTest('M13 delete by the stored owner still works', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const postRef = doc(alice.firestore(), 'circle_v2/post_m13_foreign_owner');
  await assertSucceeds(deleteDoc(postRef));
});

// 17. T5 — sponsor relay nested bundles + parent diff guard.
// shareBundleViaCloud writes sponsor_bundles/{uid}/bundles/{docId}; the
// parent document has no live writer (legacy/stranded), so its update is
// closed entirely and only an owner delete remains.
const nestedBundlePayload = {
  ownerUid: 'alice_123',
  sponsorCode: 'SPONSOR-99',
  sponseeAlias: 'Alice',
  step: 4,
  title: 'Step 4 inventory',
  bundle: 'encrypted_payload_hex',
  status: 'pending',
  confirmation: null,
  createdAt: 1729000000005
};

await runTest('T5 nested bundle create by owner succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n1');
  await assertSucceeds(setDoc(ref, nestedBundlePayload));
});

await runTest('T5 nested bundle create by another user is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const ref = doc(mallory.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n2');
  await assertFails(setDoc(ref, nestedBundlePayload));
});

await runTest('T5 nested bundle create unauthenticated is denied', async () => {
  const anon = testEnv.unauthenticatedContext();
  const ref = doc(anon.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n3');
  await assertFails(setDoc(ref, nestedBundlePayload));
});

await runTest('T5 nested bundle create with forged ownerUid is denied', async () => {
  const mallory = testEnv.authenticatedContext('mallory_999');
  const ref = doc(mallory.firestore(), 'sponsor_bundles/mallory_999/bundles/bundle_n4');
  await assertFails(setDoc(ref, {
    ...nestedBundlePayload,
    ownerUid: 'alice_123'
  }));
});

await runTest('T5 nested bundle create with signed status is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n5');
  await assertFails(setDoc(ref, {
    ...nestedBundlePayload,
    status: 'signed'
  }));
});

await runTest('T5 nested bundle create with extra field is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n6');
  await assertFails(setDoc(ref, {
    ...nestedBundlePayload,
    isAdmin: true
  }));
});

await runTest('T5 nested bundle read by owner succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n1');
  await assertSucceeds(getDoc(ref));
});

await runTest('T5 nested bundle read by another user is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const ref = doc(bob.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n1');
  await assertFails(getDoc(ref));
});

await runTest('T5 nested bundle update by owner is denied (immutable)', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n1');
  await assertFails(updateDoc(ref, { status: 'signed' }));
});

await runTest('T5 nested bundle delete by another user is denied', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n2');
  await assertSucceeds(setDoc(ref, nestedBundlePayload));
  const bob = testEnv.authenticatedContext('bob_456');
  const bobRef = doc(bob.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n2');
  await assertFails(deleteDoc(bobRef));
});

await runTest('T5 nested bundle delete by owner succeeds', async () => {
  const alice = testEnv.authenticatedContext('alice_123');
  const ref = doc(alice.firestore(), 'sponsor_bundles/alice_123/bundles/bundle_n2');
  await assertSucceeds(deleteDoc(ref));
});

// Parent diff guard: a fresh uid keeps alice's parent doc intact.
await runTest('T5 parent bundle create by owner succeeds', async () => {
  const carol = testEnv.authenticatedContext('carol_321');
  const ref = doc(carol.firestore(), 'sponsor_bundles/carol_321');
  await assertSucceeds(setDoc(ref, {
    ownerUid: 'carol_321',
    status: 'pending',
    bundle: 'encrypted_payload_hex',
    sponsorCode: 'SPONSOR-99'
  }));
});

await runTest('T5 parent bundle owner update is denied (no self-promote status flip)', async () => {
  const carol = testEnv.authenticatedContext('carol_321');
  const ref = doc(carol.firestore(), 'sponsor_bundles/carol_321');
  await assertFails(updateDoc(ref, { status: 'signed' }));
});

await runTest('T5 parent bundle owner update of bundle field is denied', async () => {
  const carol = testEnv.authenticatedContext('carol_321');
  const ref = doc(carol.firestore(), 'sponsor_bundles/carol_321');
  await assertFails(updateDoc(ref, { bundle: 'rewritten_payload' }));
});

await runTest('T5 parent bundle update by another user is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const ref = doc(bob.firestore(), 'sponsor_bundles/carol_321');
  await assertFails(updateDoc(ref, { status: 'signed' }));
});

await runTest('T5 parent bundle delete by another user is denied', async () => {
  const bob = testEnv.authenticatedContext('bob_456');
  const ref = doc(bob.firestore(), 'sponsor_bundles/carol_321');
  await assertFails(deleteDoc(ref));
});

await runTest('T5 parent bundle delete by owner succeeds', async () => {
  const carol = testEnv.authenticatedContext('carol_321');
  const ref = doc(carol.firestore(), 'sponsor_bundles/carol_321');
  await assertSucceeds(deleteDoc(ref));
});

} finally {
  await testEnv.cleanup();
}

console.log(`\n[EMULATOR MATRIX SUMMARY] Total: ${passed + failed} | Passed: ${passed} | Failed: ${failed}`);

if (failed > 0) {
  process.exit(1);
} else {
  console.log('ALL SECURITY EMULATOR TESTS PASSED WITH ZERO FAILURES.\n');
  process.exit(0);
}
