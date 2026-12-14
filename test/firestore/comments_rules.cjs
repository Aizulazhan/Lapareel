const fs = require('node:fs');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {doc, setDoc, updateDoc, deleteDoc, getDoc, serverTimestamp} = require('firebase/firestore');

(async () => {
  const env = await initializeTestEnvironment({projectId: 'demo-lapareel', firestore: {
    host: '127.0.0.1', port: 8089, rules: fs.readFileSync('firestore.rules', 'utf8'),
  }});
  let passed = 0;
  async function allowed(p) { await assertSucceeds(p); passed++; }
  async function denied(p) { await assertFails(p); passed++; }
  try {
    await env.clearFirestore();
    const alice = env.authenticatedContext('alice').firestore();
    const bob = env.authenticatedContext('bob').firestore();
    const eve = env.authenticatedContext('eve').firestore();
    const anon = env.unauthenticatedContext().firestore();
    await allowed(setDoc(doc(alice, 'Users/alice'), {userId: 'alice', displayName: 'Alice', username: 'private_name', bio: ''}));
    await allowed(updateDoc(doc(alice, 'Users/alice'), {username: 'new_name', bio: 'Hello'}));
    await denied(getDoc(doc(bob, 'Users/alice')));
    await denied(updateDoc(doc(bob, 'Users/alice'), {username: 'hijack'}));
    await allowed(setDoc(doc(alice, 'Profiles/alice'), {userId: 'alice', displayName: 'Alice', bio: 'Hello', profileImageUrl: ''}));
    await allowed(getDoc(doc(bob, 'Profiles/alice')));
    await allowed(updateDoc(doc(alice, 'Profiles/alice'), {bio: ''}));
    await denied(updateDoc(doc(alice, 'Profiles/alice'), {username: 'private_name'}));
    await denied(updateDoc(doc(bob, 'Profiles/alice'), {bio: 'hijack'}));
    await allowed(setDoc(doc(alice, 'Users/alice/NotificationReads/like_one'), {readAt: serverTimestamp()}));
    await allowed(getDoc(doc(alice, 'Users/alice/NotificationReads/like_one')));
    await denied(getDoc(doc(bob, 'Users/alice/NotificationReads/like_one')));
    await denied(setDoc(doc(bob, 'Users/alice/NotificationReads/like_two'), {readAt: serverTimestamp()}));
    const comment = (uid, extra = {}) => ({videoId: 'video', userId: uid, userName: uid,
      text: 'Hello', createdAt: serverTimestamp(), ...extra});
    await allowed(setDoc(doc(alice, 'Comments/root'), comment('alice')));
    await denied(getDoc(doc(anon, 'Comments/root')));
    await denied(setDoc(doc(bob, 'Comments/spoof'), comment('alice')));
    await denied(setDoc(doc(bob, 'Comments/empty'), comment('bob', {text: ''})));
    await denied(setDoc(doc(bob, 'Comments/long'), comment('bob', {text: 'a'.repeat(301)})));
    await allowed(setDoc(doc(bob, 'Comments/reply'), comment('bob', {parentId: 'root', replyToName: 'alice'})));
    await denied(setDoc(doc(bob, 'Comments/missing'), comment('bob', {parentId: 'missing'})));
    await denied(setDoc(doc(bob, 'Comments/cross'), comment('bob', {parentId: 'root', videoId: 'other'})));
    await denied(setDoc(doc(bob, 'Comments/nested'), comment('bob', {parentId: 'reply'})));
    const like = {commentId: 'root', videoId: 'video', recipientId: 'alice', actorId: 'bob', actorName: 'Bob', read: false, createdAt: serverTimestamp()};
    await allowed(setDoc(doc(bob, 'CommentLikes/root_bob'), like));
    await denied(setDoc(doc(eve, 'CommentLikes/root_eve'), {...like, actorId: 'eve', recipientId: 'bob'}));
    await denied(setDoc(doc(eve, 'CommentLikes/root_bob'), like));
    await denied(setDoc(doc(bob, 'CommentLikes/duplicate'), like));
    await denied(updateDoc(doc(bob, 'CommentLikes/root_bob'), {read: true}));
    await allowed(updateDoc(doc(alice, 'CommentLikes/root_bob'), {read: true}));
    await denied(updateDoc(doc(alice, 'CommentLikes/root_bob'), {actorId: 'eve'}));
    await denied(deleteDoc(doc(eve, 'CommentLikes/root_bob')));
    await allowed(deleteDoc(doc(bob, 'CommentLikes/root_bob')));
    const deletion = {deleted: true, text: '', userName: '', replyToName: ''};
    await denied(updateDoc(doc(bob, 'Comments/root'), deletion));
    await denied(updateDoc(doc(alice, 'Comments/root'), {...deletion, userId: 'bob'}));
    await allowed(updateDoc(doc(alice, 'Comments/root'), deletion));
    await allowed(getDoc(doc(bob, 'Comments/reply')));
    await denied(updateDoc(doc(eve, 'Comments/reply'), deletion));
    await allowed(updateDoc(doc(alice, 'Comments/reply'), deletion));
    await denied(setDoc(doc(bob, 'Comments/late'), comment('bob', {parentId: 'root'})));
    await denied(setDoc(doc(bob, 'CommentLikes/root_bob'), like));
    await denied(updateDoc(doc(alice, 'Comments/root'), {deleted: false, text: 'Restore'}));
    await allowed(updateDoc(doc(bob, 'Comments/reply'), deletion));
    await allowed(setDoc(doc(bob, 'VideoLikes/video_bob'), {videoId: 'video', userId: 'bob', createdAt: serverTimestamp()}));
    await denied(setDoc(doc(eve, 'VideoLikes/video_bob'), {videoId: 'video', userId: 'bob', createdAt: serverTimestamp()}));
    await denied(deleteDoc(doc(eve, 'VideoLikes/video_bob')));
    await allowed(deleteDoc(doc(bob, 'VideoLikes/video_bob')));
    await allowed(setDoc(doc(bob, 'VideoShares/share'), {videoId: 'video', userId: 'bob', createdAt: serverTimestamp()}));
    await denied(setDoc(doc(eve, 'VideoShares/spoof'), {videoId: 'video', userId: 'bob', createdAt: serverTimestamp()}));
    console.log(`${passed} comment security checks passed.`);
  } finally { await env.cleanup(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
