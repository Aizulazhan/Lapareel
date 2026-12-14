'use strict';
// Administrator-only CLI, using Application Default Credentials. Never ship in the app.
const {initializeApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
initializeApp({projectId: process.env.GOOGLE_CLOUD_PROJECT || 'lapareel'});
const db = getFirestore();

async function main() {
  const [action, id, ...notes] = process.argv.slice(2);
  if (action === 'list') {
    const docs = await db.collection('Videos').where('moderationStatus', '==', 'review').limit(100).get();
    for (const doc of docs.docs) console.log(doc.id, doc.data().title, doc.data().moderationReason);
    return;
  }
  if (action === 'queue-legacy') {
    // Paginate, and recheck transactionally to avoid overwriting an in-flight review.
    let last;
    let queued = 0;
    while (true) {
      let query = db.collection('Videos').orderBy('__name__').limit(200);
      if (last) query = query.startAfter(last);
      const page = await query.get();
      if (page.empty) break;
      for (const doc of page.docs) {
        await db.runTransaction(async tx => {
          const current = await tx.get(doc.ref);
          if (current.exists && !current.data().moderationStatus) {
            tx.update(doc.ref, {moderationStatus: 'pending', reviewAttempts: 0});
            queued++;
          }
        });
      }
      last = page.docs.at(-1);
    }
    console.log(`Queued ${queued} legacy videos. Unsupported external URLs will need manual review.`);
    return;
  }
  if (!['approve', 'reject', 'retry'].includes(action) || !id || id.includes('/')) {
    throw new Error('Usage: node admin-review.js list | queue-legacy | retry ID | approve ID NOTE | reject ID NOTE');
  }
  if (action !== 'retry' && !notes.length) throw new Error('A human review note is required. Watch the video before deciding.');
  await db.collection('Videos').doc(id).update({
    moderationStatus: {approve: 'approved', reject: 'rejected', retry: 'pending'}[action],
    moderationReason: action === 'retry' ? 'Queued for another food check.' : notes.join(' '),
    moderationModel: 'human-review', moderatedAt: FieldValue.serverTimestamp(),
    reviewAttempts: 0, reviewToken: FieldValue.delete(), reviewLeaseUntil: FieldValue.delete(),
  });
  console.log(`${action}: ${id}`);
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
