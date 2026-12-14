// Uses the existing local Firebase CLI administrator login; never logs tokens.
const path = require('node:path');
const auth = require(path.join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib/auth.js'));
async function main() {
  const email = process.argv[2];
  if (!email || !email.includes('@')) throw Error('Usage: node grant-upload-role-cli.cjs <test-account-email>');
  const account = auth.getGlobalDefaultAccount();
  if (!account) throw Error('Run firebase login first.');
  const token = await auth.getAccessToken(account.tokens.refresh_token, ['https://www.googleapis.com/auth/cloud-platform']);
  async function call(method, body) {
    const response = await fetch(`https://identitytoolkit.googleapis.com/v1/projects/lapareel/accounts:${method}`, {
      method: 'POST', headers: { Authorization: `Bearer ${token.access_token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(body)
    });
    if (!response.ok) throw Error(`Firebase account ${method} failed (${response.status}).`);
    return response.json();
  }
  const { users = [] } = await call('lookup', { email: [email] });
  if (users.length !== 1) throw Error('Expected exactly one matching Firebase account.');
  const user = users[0];
  const claims = JSON.parse(user.customAttributes || '{}');
  if (claims.role && claims.role !== 'authenticated') throw Error('Existing role differs; refusing to overwrite it.');
  if (claims.role !== 'authenticated') {
    await call('update', { localId: user.localId, customAttributes: JSON.stringify({ ...claims, role: 'authenticated' }) });
  }
  const verified = await call('lookup', { localId: [user.localId] });
  if (JSON.parse(verified.users?.[0]?.customAttributes || '{}').role !== 'authenticated') throw Error('Claim verification failed.');
  console.log(`Verified Supabase upload role for ${email}.`);
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
