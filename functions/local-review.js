'use strict';
const {setTimeout: delay} = require('node:timers/promises');
const {localDatabase} = require('./local-db');
const {reviewVideo} = require('./review-worker');
const {ProviderError} = require('./moderation');

function eligible(data, now = Date.now()) {
  return data.moderationStatus === 'pending' ||
    (data.moderationStatus === 'processing' && (data.reviewLeaseUntil?.toMillis() ?? 0) <= now);
}

async function main(args = process.argv.slice(2)) {
  const check = args.includes('--check');
  const once = args.includes('--once');
  if (args.some(arg => !['--check', '--once'].includes(arg))) throw new Error('Usage: node local-review.js [--check | --once]');
  if (!check) throw new Error('AI review is disabled. Use the admin dashboard for manual approval.');
  const apiKey = process.env.GEMINI_API_KEY?.trim();
  if (!check && !apiKey) throw new Error('Use scripts/start-local-review.ps1 to enter your Gemini key securely.');
  const db = localDatabase();
  const model = process.env.FOOD_REVIEW_MODEL || 'gemini-3.5-flash-lite';
  let stopped = false;
  const stop = () => { stopped = true; console.log('Stopping after the current video finishes.'); };
  process.on('SIGINT', stop);
  process.on('SIGTERM', stop);
  try {
    if (check) {
      for (const status of ['pending', 'processing', 'review', 'approved', 'rejected']) {
        const result = await db.collection('Videos').where('moderationStatus', '==', status).count().get();
        console.log(`${status}: ${result.data().count}`);
      }
      console.log('Firebase connection OK. No videos changed; no Gemini requests made.');
      return;
    }
    console.log(`Local food checker: ${model}. Keep this window open. Ctrl+C stops it.`);
    console.log('Use an unbilled Gemini project for free-tier testing. No automatic model or billing upgrades.');
    do {
      // No composite index needed. Page through all candidates so leased jobs cannot block the queue.
      let last;
      do {
        let query = db.collection('Videos').where('moderationStatus', 'in', ['pending', 'processing']).limit(50);
        if (last) query = query.startAfter(last);
        const page = await query.get();
        if (page.empty) break;
        for (const doc of page.docs) {
          if (stopped) break;
          if (!eligible(doc.data())) continue;
          console.log(`Checking ${doc.id}…`);
          try {
            await reviewVideo(db, doc.ref, {apiKey, model, project: process.env.GCLOUD_PROJECT || 'lapareel'});
            const current = await doc.ref.get();
            console.log(`${doc.id}: ${current.exists ? current.data().moderationStatus : 'deleted'}`);
          } catch (error) {
            if (error instanceof ProviderError && [400, 401, 403, 404, 429].includes(error.status)) {
              throw new Error(`Gemini returned ${error.status}. Check the API key, model access or free quota. Stopping; videos stay out of Home. Retry after fixing this or after quota resets.`);
            }
            console.log(`${doc.id}: temporarily unavailable; retry after its review lease expires.`);
          }
          if (!stopped) await delay(5000);
        }
        last = page.docs.at(-1);
      } while (!stopped);
      if (!once && !stopped) await delay(30000);
    } while (!once && !stopped);
  } finally {
    process.off('SIGINT', stop);
    process.off('SIGTERM', stop);
    await db.terminate();
  }
}
if (require.main === module) main().catch(error => {
  // Never print HTTP request objects, authentication metadata, or stack traces.
  console.error(error instanceof ProviderError ? `Gemini error ${error.status}` : error.message);
  process.exitCode = 1;
});
module.exports = {eligible, main};
