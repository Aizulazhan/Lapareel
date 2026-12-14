const fs = require('node:fs');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {doc, setDoc, updateDoc, deleteDoc, serverTimestamp} = require('firebase/firestore');
(async () => {
  const env = await initializeTestEnvironment({projectId: 'demo-lapareel', firestore: {
    host: '127.0.0.1', port: 8089, rules: fs.readFileSync('firestore.rules', 'utf8'),
  }});
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async context => {
      await setDoc(doc(context.firestore(), 'FoodCatalog/nasi-lemak'), {name: 'Nasi lemak', category: 'Nasi', active: true});
      await setDoc(doc(context.firestore(), 'FoodCatalog/roti-canai'), {name: 'Roti canai', category: 'Roti', active: true});
    });
    const alice = env.authenticatedContext('alice').firestore();
    const bob = env.authenticatedContext('bob').firestore();
    const admin = env.authenticatedContext('admin', {admin: true}).firestore();
    const fakeAdmin = env.authenticatedContext('fake-admin', {admin: 'true'}).firestore();
    const ref = doc(alice, 'Videos/video');
    const video = {videoId: 'video', uploaderId: 'alice', title: 'Cooking', description: '', category: 'Nasi',
      videoUrl: 'https://example.com/file.mp4', likesCount: 0, uploadDate: serverTimestamp(), moderationStatus: 'pending', foodId: 'nasi-lemak', dishName: 'Nasi lemak'};
    const noFood = {...video}; delete noFood.foodId;
    await assertFails(setDoc(ref, noFood));
    await assertFails(setDoc(ref, {...video, foodId: 'fake-food'}));
    await assertFails(setDoc(ref, {...video, dishName: 'Fake food'}));
    await assertFails(setDoc(ref, {...video, category: 'Korean'}));
    await assertFails(setDoc(doc(alice, 'FoodCatalog/fake-food'), {name: 'Fake food', active: true}));
    await assertFails(setDoc(ref, {...video, moderationStatus: 'approved'}));
    const legacy = {...video}; delete legacy.moderationStatus;
    await assertFails(setDoc(ref, legacy));
    await assertSucceeds(setDoc(ref, video));
    await assertSucceeds(updateDoc(ref, {dishName: 'Nasi lemak'}));
    await assertFails(updateDoc(ref, {dishName: 42}));
    await assertFails(updateDoc(ref, {dishName: 'a'.repeat(81)}));
    await assertFails(updateDoc(doc(bob, 'Videos/video'), {dishName: 'Burger'}));
    await assertFails(updateDoc(ref, {moderationStatus: 'approved'}));
    await assertFails(updateDoc(ref, {moderationReason: 'Trust me', moderationConfidence: 1}));
    await assertFails(updateDoc(ref, {videoUrl: 'https://example.com/replacement.mp4'}));
    await assertFails(updateDoc(ref, {reviewAttempts: 0}));
    await assertFails(updateDoc(doc(bob, 'Videos/video'), {title: 'Hijack'}));
    await assertSucceeds(updateDoc(ref, {title: 'Rice', thumbnailUrl: 'https://example.com/cover.jpg'}));
    const decision = {moderationStatus: 'approved', moderationReason: '', moderationModel: 'human-review', moderatedBy: 'admin', moderatedAt: serverTimestamp()};
    await assertFails(updateDoc(doc(bob, 'Videos/video'), decision));
    await assertFails(updateDoc(doc(fakeAdmin, 'Videos/video'), decision));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, moderatedBy: 'bob'}));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, moderationReason: 'Custom comment'}));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, title: 'Changed title'}));
    await assertFails(setDoc(doc(alice, 'Users/alice'), {userId: 'alice', admin: true}));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, foodId: 'fake', dishName: 'Fake', category: 'Roti'}));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, foodId: 'roti-canai', dishName: 'Nasi lemak', category: 'Roti'}));
    await assertFails(updateDoc(doc(bob, 'Videos/video'), {...decision, foodId: 'roti-canai', dishName: 'Roti canai', category: 'Roti'}));
    await assertSucceeds(updateDoc(doc(admin, 'Videos/video'), {...decision, foodId: 'roti-canai', dishName: 'Roti canai', category: 'Roti'}));
    await assertFails(updateDoc(doc(admin, 'Videos/video'), {...decision, moderationStatus: 'rejected'}));
    await assertFails(updateDoc(ref, {moderationStatus: 'pending'}));
    await assertFails(deleteDoc(doc(bob, 'Videos/video')));
    await assertSucceeds(deleteDoc(ref));
    await assertSucceeds(setDoc(doc(alice, 'Videos/reject'), {...video, videoId: 'reject'}));
    await assertFails(updateDoc(doc(admin, 'Videos/reject'), {...decision, moderationStatus: 'rejected'}));
    await assertFails(updateDoc(doc(admin, 'Videos/reject'), {...decision, moderationStatus: 'rejected', moderationReason: 'Custom comment'}));
    await assertSucceeds(updateDoc(doc(admin, 'Videos/reject'), {...decision, moderationStatus: 'rejected', moderationReason: 'Non-food related'}));
    console.log('Manual moderation security checks passed.');
  } finally { await env.cleanup(); }
})().catch(error => {console.error(error); process.exitCode = 1;});
