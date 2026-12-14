'use strict';
const {FieldValue, Timestamp} = require('firebase-admin/firestore');
const {randomUUID} = require('node:crypto');
const {ReviewRequired, validateVideoUrl, downloadVideo, classifyVideo} = require('./moderation');

async function reviewVideo(db, ref, {apiKey, model, project = 'lapareel', supabaseOrigin = 'https://ddgwxguxxbbtcqyilcpj.supabase.co'}) {
  const token = randomUUID();
  const video = await db.runTransaction(async tx => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const data = snap.data();
    if (!['pending', 'processing'].includes(data.moderationStatus)) return null;
    if (data.moderationStatus === 'processing' && data.reviewLeaseUntil?.toMillis() > Date.now()) {
      throw new Error('Review already running; retry after lease expires');
    }
    if ((data.reviewAttempts ?? 0) >= 3) {
      tx.update(ref, {moderationStatus: 'review', moderationReason: 'The automatic food check could not finish. Administrator review is required.',
        moderatedAt: FieldValue.serverTimestamp()});
      return null;
    }
    tx.update(ref, {
      moderationStatus: 'processing', moderationReason: 'Checking this video for food content.',
      reviewStartedAt: FieldValue.serverTimestamp(),
      reviewToken: token, reviewAttempts: (data.reviewAttempts ?? 0) + 1,
      reviewLeaseUntil: Timestamp.fromMillis(Date.now() + 600000),
    });
    return data;
  });
  if (!video) return;
  const finish = async result => db.runTransaction(async tx => {
    const current = await tx.get(ref);
    // Never resurrect a deleted video, or overwrite a newer administrator decision.
    if (!current.exists || current.data().reviewToken !== token || current.data().moderationStatus !== 'processing') return;
    tx.update(ref, {
      moderationStatus: result.status, moderationReason: result.reason,
      moderationEvidence: result.evidence ?? '', moderationConfidence: result.confidence ?? null,
      moderationModel: model, moderatedAt: FieldValue.serverTimestamp(),
      reviewLeaseUntil: FieldValue.delete(), reviewToken: FieldValue.delete(),
    });
  });
  try {
    const source = validateVideoUrl(video.videoUrl, video.uploaderId, ref.id, {
      supabaseOrigin: supabaseOrigin, firebaseBuckets: [`${project}.firebasestorage.app`, `${project}.appspot.com`],
    });
    const bytes = await downloadVideo(source.url);
    await finish(await classifyVideo(bytes, source.mime, {apiKey: apiKey, model: model}));
  } catch (error) {
    if (error instanceof ReviewRequired) {
      await finish({status: 'review', reason: 'This video could not be confidently checked. Administrator review is required before it appears in Home.'});
      return;
    }
    // A retry reclaims this token after the lease. Fail closed on network/provider errors.
    console.error('Food review failed; retry scheduled', {videoId: ref.id, errorType: error.name});
    throw error;
  }
}
module.exports = {reviewVideo};
