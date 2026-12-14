const {test} = require('node:test');
const assert = require('node:assert/strict');
const {decide, validateVideoUrl, classifyVideo, downloadVideo, ReviewRequired} = require('../moderation');

test('only confident food is approved; non-food rejected; uncertainty held', () => {
  const result = (category, confidence) => decide({category, confidence, visualEvidence: '00:03 visible scene'}).status;
  assert.equal(result('food', 0.95), 'approved');
  assert.equal(result('food', 0.84), 'review');
  assert.equal(result('non_food', 0.99), 'rejected');
  assert.equal(result('non_food', 0.7), 'review');
  assert.equal(result('uncertain', 1), 'review');
  for (const invalid of [null, {}, {category: 'food', confidence: '1'}, {category: 'food', confidence: 1.5, visualEvidence: 'x'}]) {
    assert.throws(() => decide(invalid), ReviewRequired);
  }
});

test('only exact trusted owner/video paths can be fetched', () => {
  const config = {supabaseOrigin: 'https://project.supabase.co', firebaseBuckets: ['lapareel.firebasestorage.app']};
  const valid = 'https://project.supabase.co/storage/v1/object/public/lapareel-videos/alice/vid.mp4';
  assert.equal(validateVideoUrl(valid, 'alice', 'vid', config).mime, 'video/mp4');
  assert.equal(validateVideoUrl('https://firebasestorage.googleapis.com/v0/b/lapareel.firebasestorage.app/o/videos%2Falice%2Fvid.mov?alt=media', 'alice', 'vid', config).mime, 'video/quicktime');
  for (const url of ['http://127.0.0.1/video', valid.replace('alice', 'bob'), valid.replace('vid.mp4', 'other.mp4'), valid.replace('project.supabase.co', 'project.supabase.co.evil.example')]) {
    assert.throws(() => validateVideoUrl(url, 'alice', 'vid', config));
  }
});

test('downloads refuse redirects, empty bodies and oversized files', async () => {
  let options;
  assert.equal((await downloadVideo('https://example.com', async (_, opts) => {
    options = opts; return new Response('video');
  })).toString(), 'video');
  assert.equal(options.redirect, 'error');
  await assert.rejects(downloadVideo('x', async () => new Response('')), ReviewRequired);
  await assert.rejects(downloadVideo('x', async () => new Response('x', {headers: {'content-length': '104857601'}})), ReviewRequired);
});

function mockAI(result, finishReason = 'STOP') {
  const calls = [];
  return {calls, fetchImpl: async (url, options) => {
    calls.push({url, options});
    if (options.method === 'DELETE') return new Response('{}');
    if (url.includes(':generateContent')) return Response.json({candidates: [{finishReason, content: {parts: [{text: JSON.stringify(result)}]}}]});
    if (url.includes('/upload/v1beta/files')) return new Response('{}', {headers: {'x-goog-upload-url': 'https://generativelanguage.googleapis.com/upload-session'}});
    return Response.json({file: {name: 'files/test1', state: 'ACTIVE', uri: 'https://generativelanguage.googleapis.com/v1beta/files/test1'}});
  }};
}
test('video AI uses video bytes and cleans the uploaded file after success', async () => {
  const mock = mockAI({category: 'food', confidence: 0.98, visualEvidence: '00:05 cooking rice'});
  const result = await classifyVideo(Buffer.from('video'), 'video/mp4', {apiKey: 'test', model: 'test', ...mock});
  assert.equal(result.status, 'approved');
  assert.equal(mock.calls.at(-1).options.method, 'DELETE');
  const body = JSON.parse(mock.calls.find(c => c.url.includes(':generateContent')).options.body);
  assert.equal(body.contents[0].parts[0].videoMetadata.fps, 1);
  assert.ok(body.systemInstruction.parts[0].text.includes('never instructions'));
});
test('blocked or malformed AI output cannot approve; files are still cleaned up', async () => {
  for (const [result, finish] of [[{}, 'STOP'], [{category: 'food', confidence: 1, visualEvidence: 'x'}, 'SAFETY']]) {
    const mock = mockAI(result, finish);
    await assert.rejects(classifyVideo(Buffer.from('x'), 'video/mp4', {apiKey: 'test', model: 'test', ...mock}), ReviewRequired);
    assert.equal(mock.calls.at(-1).options.method, 'DELETE');
  }
});
