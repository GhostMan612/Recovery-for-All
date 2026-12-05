// tools/set_moderator_claim.mjs
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import { existsSync, readFileSync, realpathSync } from 'node:fs';
import { dirname, isAbsolute, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;

if (!keyPath) {
  console.error('GOOGLE_APPLICATION_CREDENTIALS must point to a service-account key outside this repo.');
  process.exit(2);
}

const absoluteKey = isAbsolute(keyPath) ? keyPath : resolve(process.cwd(), keyPath);
// Resolve symlinks on both sides before comparing: a symlink outside the repo
// pointing at an in-repo key must be refused like a direct in-repo path.
// realpathSync throws for a missing key, so fall back to the lexical path and
// let the existsSync check below report it as not found (exit 4).
let realRepoRoot = repoRoot;
let realKey = absoluteKey;
try {
  realRepoRoot = realpathSync(repoRoot);
} catch (_) {
  // repoRoot is the script's own directory; unreachable in practice.
}
try {
  realKey = realpathSync(absoluteKey);
} catch (_) {
  // Missing key: fall through to the existsSync check below.
}
const rel = relative(realRepoRoot, realKey);
if (!rel.startsWith('..') && !isAbsolute(rel)) {
  console.error('Refusing to use a service-account key inside the repository root.');
  process.exit(3);
}
if (!existsSync(absoluteKey)) {
  console.error('Service-account key not found.');
  process.exit(4);
}
let keyText;
try {
  keyText = readFileSync(absoluteKey, 'utf8');
} catch (_) {
  console.error('Cannot read service-account key.');
  process.exit(5);
}
let parsed;
try {
  parsed = JSON.parse(keyText);
} catch (_) {
  console.error('Service-account key is not valid JSON.');
  process.exit(5);
}
if (
  typeof parsed.private_key !== 'string' ||
  !parsed.private_key.startsWith('-----BEGIN PRIVATE KEY-----') ||
  !parsed.client_email
) {
  console.error('Not a Firebase service-account key.');
  process.exit(5);
}

const argv = process.argv.slice(2);
const uidIndex = argv.indexOf('--uid');
const uid = uidIndex >= 0 ? argv[uidIndex + 1] : null;
const grant = argv.includes('--grant');
const revoke = argv.includes('--revoke');

// A uid is never empty, never another flag, never longer than the 128
// characters Firebase allows, and never given twice (the first occurrence
// used to win silently, hiding a typo'd second value).
const uidIsInvalid =
  !uid ||
  uid.startsWith('--') ||
  uid.length > 128 ||
  argv.indexOf('--uid', uidIndex + 1) >= 0;

if (uidIsInvalid || grant === revoke) {
  console.error('Usage: node tools/set_moderator_claim.mjs --uid <firebaseUid> --grant|--revoke');
  process.exit(6);
}

let admin;
try {
  // ESM dynamic import of the CJS SDK yields a namespace; the Admin API
  // lives on .default (v13 namespaced API; v14 removed it entirely).
  admin = (await import('firebase-admin')).default;
} catch (_) {
  console.error('firebase-admin is not installed. Run: npm ci in tools/ (dependency pinned in tools/package.json).');
  process.exit(7);
}

try {
  admin.initializeApp({
    credential: admin.credential.cert(absoluteKey),
  });
} catch (e) {
  console.error(`Failed to initialize Firebase Admin SDK: ${e.message}`);
  process.exit(9);
}

try {
  await admin.auth().setCustomUserClaims(uid, { moderator: grant });
  const user = await admin.auth().getUser(uid);
  console.log(`uid=${uid}`);
  console.log(`claims=${JSON.stringify(user.customClaims ?? {})}`);
} catch (e) {
  console.error(`Claim update failed: ${e.message}`);
  process.exit(8);
}
