'use strict';
const path = require('node:path');
const {Firestore} = require('firebase-admin/firestore');

function localDatabase(project = process.env.GCLOUD_PROJECT || 'lapareel') {
  if (process.env.FIRESTORE_EMULATOR_HOST) return new Firestore({projectId: project});
  // Reuse the administrator's Firebase CLI OAuth login in memory only.
  const root = process.env.FIREBASE_TOOLS_PATH || path.join(process.env.APPDATA || '', 'npm/node_modules/firebase-tools');
  let auth, api;
  try {
    auth = require(path.join(root, 'lib/auth.js'));
    api = require(path.join(root, 'lib/api.js'));
  } catch (_) { throw new Error('Firebase CLI not found. Install firebase-tools or set FIREBASE_TOOLS_PATH.'); }
  const account = auth.getGlobalDefaultAccount();
  if (!account?.tokens?.refresh_token) throw new Error('Run firebase login first.');
  return new Firestore({
    projectId: project,
    credentials: {type: 'authorized_user', client_id: api.clientId(), client_secret: api.clientSecret(),
      refresh_token: account.tokens.refresh_token},
  });
}
module.exports = {localDatabase};
