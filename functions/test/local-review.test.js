const {test} = require('node:test');
const assert = require('node:assert/strict');
const {eligible, main} = require('../local-review');
const {ProviderError, classifyVideo} = require('../moderation');

test('local runner only considers pending and expired processing leases', () => {
  assert.equal(eligible({moderationStatus: 'pending'}), true);
  assert.equal(eligible({moderationStatus: 'processing', reviewLeaseUntil: {toMillis: () => 200}}, 100), false);
  assert.equal(eligible({moderationStatus: 'processing', reviewLeaseUntil: {toMillis: () => 50}}, 100), true);
  for (const status of ['approved', 'rejected', 'review', undefined]) {
    assert.equal(eligible({moderationStatus: status}), false);
  }
});
test('unsupported flags fail before connecting or modifying videos', async () => {
  await assert.rejects(main(['--approve-all']), /Usage/);
});

test('manual approval mode blocks local AI processing before connecting', async () => {
  await assert.rejects(main([]), /AI review is disabled/);
  await assert.rejects(main(['--once']), /AI review is disabled/);
});
test('quota errors expose only an HTTP status, not credentials or response bodies', async () => {
  await assert.rejects(classifyVideo(Buffer.from('video'), 'video/mp4', {
    apiKey: 'secret-test-key', model: 'test',
    fetchImpl: async () => new Response('private provider details', {status: 429}),
  }), error => error instanceof ProviderError && error.status === 429 &&
    !error.message.includes('secret') && !error.message.includes('private'));
});
