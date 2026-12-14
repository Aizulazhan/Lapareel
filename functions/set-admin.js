'use strict';
// Trusted workstation only. Uses Application Default Credentials, never app credentials.
const {initializeApp} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
initializeApp({projectId: process.env.GOOGLE_CLOUD_PROJECT || 'lapareel'});
async function main() {
  const [uid, action] = process.argv.slice(2);
  if (!uid || !['grant', 'revoke'].includes(action)) throw new Error('Usage: node functions/set-admin.js FIREBASE_UID grant|revoke');
  const auth = getAuth();
  const user = await auth.getUser(uid);
  const claims = {...user.customClaims};
  if (action === 'grant') claims.admin = true;
  else delete claims.admin;
  await auth.setCustomUserClaims(uid, claims);
  if (action === 'revoke') await auth.revokeRefreshTokens(uid);
  console.log(`Admin access ${action === 'grant' ? 'granted' : 'revoked'} for ${uid}. Sign out and sign in again to refresh access.`);
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
