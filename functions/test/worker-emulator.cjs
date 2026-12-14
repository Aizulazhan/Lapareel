// Run only through firebase emulators:exec, never against a live project.
const assert = require('node:assert/strict');
if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error('Firestore emulator required');
process.env.GCLOUD_PROJECT = 'demo-lapareel';
process.env.GEMINI_API_KEY = 'mock-key';
process.env.VIDEO_SUPABASE_ORIGIN = 'https://ddgwxguxxbbtcqyilcpj.supabase.co';
process.env.FOOD_REVIEW_MODEL = 'mock-model';
const {reviewFoodVideo} = require('../index');
const {getFirestore, Timestamp} = require('firebase-admin/firestore');
const db = getFirestore();
let calls = 0;
let fail = false;
let duringClassification = async () => {};
global.fetch = async (url, options) => {
  if (url.includes('supabase.co')) {
    if (fail) throw new Error('Simulated provider outage');
    return new Response('mock video bytes');
  }
  if (options.method === 'DELETE') return new Response('{}');
  if (url.includes(':generateContent')) {
    calls++;
    await duringClassification();
    return Response.json({candidates: [{finishReason: 'STOP', content: {parts: [{text: JSON.stringify({
      category: 'food', confidence: 0.99, visualEvidence: '00:01 rice being cooked',
    })}]}}]});
  }
  if (url.includes('/upload/v1beta/files')) return new Response('{}', {headers: {'x-goog-upload-url': 'https://generativelanguage.googleapis.com/session'}});
  return Response.json({file: {name: 'files/mock', state: 'ACTIVE', uri: 'https://generativelanguage.googleapis.com/v1beta/files/mock'}});
};

async function create(id) {
  const ref = db.collection('Videos').doc(id);
  await ref.set({uploaderId: 'alice', moderationStatus: 'pending',
    videoUrl: `https://ddgwxguxxbbtcqyilcpj.supabase.co/storage/v1/object/public/lapareel-videos/alice/${id}.mp4`});
  return {ref, event: {data: {before: {exists: false}, after: await ref.get()}}};
}

(async () => {
  const good = await create('worker-good');
  await reviewFoodVideo.run(good.event);
  assert.equal((await good.ref.get()).data().moderationStatus, 'approved');
  assert.equal(calls, 1);
  await reviewFoodVideo.run(good.event);
  assert.equal(calls, 1, 'duplicate delivery must not call AI again');

  const removed = await create('worker-deleted');
  duringClassification = () => removed.ref.delete();
  await reviewFoodVideo.run(removed.event);
  assert.equal((await removed.ref.get()).exists, false, 'deleted video must not be recreated');

  const override = await create('worker-override');
  duringClassification = () => override.ref.update({moderationStatus: 'rejected', moderationReason: 'Human decision'});
  await reviewFoodVideo.run(override.event);
  assert.equal((await override.ref.get()).data().moderationStatus, 'rejected');
  duringClassification = async () => {};

  const broken = await create('worker-broken');
  fail = true;
  for (let attempt = 1; attempt <= 3; attempt++) {
    await assert.rejects(reviewFoodVideo.run(broken.event));
    assert.equal((await broken.ref.get()).data().moderationStatus, 'processing');
    await assert.rejects(reviewFoodVideo.run(broken.event), /already running/);
    assert.equal((await broken.ref.get()).data().reviewAttempts, attempt);
    await broken.ref.update({reviewLeaseUntil: Timestamp.fromMillis(0)});
  }
  await reviewFoodVideo.run(broken.event);
  assert.equal((await broken.ref.get()).data().moderationStatus, 'review');
  fail = false;
  const local = await create('worker-local');
  await require('../local-review').main(['--once']);
  assert.equal((await local.ref.get()).data().moderationStatus, 'approved');
  const limited = await create('worker-limited');
  const normalFetch = global.fetch;
  global.fetch = async (url, options) => url.includes('/upload/v1beta/files')
    ? new Response('Quota exceeded', {status: 429}) : normalFetch(url, options);
  await assert.rejects(require('../local-review').main(['--once']), /Gemini returned 429/);
  assert.equal((await limited.ref.get()).data().moderationStatus, 'processing');
  global.fetch = normalFetch;
  console.log('Worker integration passed: approval, duplicate delivery, deletion race, admin override, leases, retry exhaustion.');
})().catch(error => {console.error(error); process.exitCode = 1;}).finally(() => db.terminate());
