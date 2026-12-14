'use strict';
const {onDocumentCreated, onDocumentUpdated} = require('firebase-functions/v2/firestore');
const {getMessaging} = require('firebase-admin/messaging');
const {getFirestore} = require('firebase-admin/firestore');

const options = document => ({document, region: 'asia-southeast1'});

async function send(recipient, actor, body, data = {}) {
  if (!recipient || recipient === actor) return;
  const db = getFirestore();
  const snapshot = await db.collection('Users').doc(recipient).collection('PushTokens').get();
  const docs = snapshot.docs.filter(doc => typeof doc.data().token === 'string');
  for (let i = 0; i < docs.length; i += 500) {
    const batch = docs.slice(i, i + 500);
    const result = await getMessaging().sendEachForMulticast({
      tokens: batch.map(doc => doc.data().token),
      notification: {title: 'Lapareel', body}, data,
      android: {priority: 'high', notification: {channelId: 'lapareel_activity', sound: 'default'}},
      apns: {payload: {aps: {sound: 'default'}}},
    });
    await Promise.all(result.responses.map((response, index) => {
      const code = response.error?.code;
      if (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token') {
        return batch[index].ref.delete();
      }
      if (!response.success) console.error('Push delivery failed:', code);
      return null;
    }));
  }
}

async function videoActivity(event, action) {
  const data = event.data?.data();
  if (!data?.videoId || !data.userId) return;
  const video = await getFirestore().collection('Videos').doc(data.videoId).get();
  if (!video.exists) return;
  await send(video.data().uploaderId, data.userId, `Someone ${action} your video.`, {videoId: data.videoId});
}

exports.notifyVideoLike = onDocumentCreated(options('VideoLikes/{id}'), event => videoActivity(event, 'liked'));
exports.notifyComment = onDocumentCreated(options('Comments/{id}'), event => videoActivity(event, 'commented on'));
exports.notifyShare = onDocumentCreated(options('VideoShares/{id}'), event => videoActivity(event, 'shared'));
exports.notifyFollow = onDocumentCreated(options('Follows/{id}'), event => {
  const data = event.data?.data();
  return data ? send(data.followingId, data.followerId, 'Someone started following you.') : null;
});
exports.notifyCommentLike = onDocumentCreated(options('CommentLikes/{id}'), event => {
  const data = event.data?.data();
  return data ? send(data.recipientId, data.actorId, 'Someone liked your comment.', {videoId: data.videoId || ''}) : null;
});
exports.notifyVideoStatus = onDocumentUpdated(options('Videos/{id}'), event => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!after || before?.moderationStatus === after.moderationStatus) return null;
  const messages = {approved: 'Your video is ready for Home.', rejected: 'Your video was not approved.', review: 'Your video needs review.'};
  const body = messages[after.moderationStatus];
  return body ? send(after.uploaderId, null, body, {videoId: event.params.id}) : null;
});
