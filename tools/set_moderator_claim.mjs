// tools/set_moderator_claim.mjs
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import { existsSync, readFileSync } from 'fs';
import { dirname, isAbsolute, relative, resolve } from 'path';
import { fileURLToPath } from 'url';

const repoRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;

if (!keyPath) {
  console.error('GOOGLE_APPLICATION_CREDENTIALS must point to a service-account key outside this repo.');
  process.exit(2);
}

const absoluteKey = isAbsolute(keyPath) ? keyPath : resolve(process.cwd(), keyPath);
const rel = relative(repoRoot, absoluteKey);
if (!rel.startsWith('..') && !isAbsolute(rel)) {
  console.error('Refusing to use a service-account key inside the repository root.');
  process.exit(3);
}
if (!existsSync(absoluteKey)) {
  console.error('Service-account key not found.');
  process.exit(4);
}
try {
  const parsed = JSON.parse(readFileSync(absoluteKey, 'utf8'));
  if (!parsed.private_key || !parsed.client_email) {
    console.error('Not a Firebase service-account key.');
    process.exit(5);
  }
} catch (_) {
  console.error('Service-account key is not valid JSON.');
  process.exit(5);
}

const argv = process.argv.slice(2);
const uidIndex = argv.indexOf('--uid');
const uid = uidIndex >= 0 ? argv[uidIndex + 1] : null;
const grant = argv.includes('--grant');
const revoke = argv.includes('--revoke');

if (!uid || grant === revoke) {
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

admin.initializeApp({
  credential: admin.credential.cert(absoluteKey),
});

try {
  await admin.auth().setCustomUserClaims(uid, { moderator: grant });
  const user = await admin.auth().getUser(uid);
  console.log(`uid=${uid}`);
  console.log(`claims=${JSON.stringify(user.customClaims ?? {})}`);
} catch (e) {
  console.error(`Claim update failed: ${e.message}`);
  process.exit(8);
}
