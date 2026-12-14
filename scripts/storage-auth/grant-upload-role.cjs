// Run only on a trusted administrator machine. No credentials go into Flutter.
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

async function main() {
  const uids = process.argv.slice(2);
  if (!uids.length) throw new Error('Usage: node grant-upload-role.cjs <Firebase-UID> [more UIDs]');
  const app = initializeApp({ credential: applicationDefault(), projectId: 'lapareel' });
  const auth = getAuth(app);
  for (const uid of uids) {
    const user = await auth.getUser(uid);
    const claims = user.customClaims || {};
    if (claims.role && claims.role !== 'authenticated') {
      throw new Error(`Account ${uid} already has a different role; refusing to overwrite it.`);
    }
    await auth.setCustomUserClaims(uid, { ...claims, role: 'authenticated' });
    console.log(`Enabled Supabase uploads for ${uid}`);
  }
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
