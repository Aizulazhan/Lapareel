const fs = require('node:fs');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {doc, setDoc, getDoc, serverTimestamp} = require('firebase/firestore');
(async () => {
  const env = await initializeTestEnvironment({projectId: 'demo-lapareel', firestore: {
    host: '127.0.0.1', port: 8089, rules: fs.readFileSync('firestore.rules', 'utf8'),
  }});
  try {
    await env.clearFirestore();
    const alice = env.authenticatedContext('alice').firestore();
    const bob = env.authenticatedContext('bob').firestore();
    const order = {orderId: 'order', userId: 'alice', restaurantId: 'demo-0', restaurantName: 'Dapur Kampung',
      items: [{itemId: 'demo-0-dish-0', name: 'Nasi lemak', quantity: 1, unitPrice: 6.5, subtotal: 6.5}],
      subtotal: 6.5, deliveryFee: 2, promoDiscount: 0, totalAmount: 8.5, status: 'Confirmed',
      orderDate: serverTimestamp(), isDemo: true, paymentMethod: 'demo-card', paymentStatus: 'simulated'};
    const ref = doc(alice, 'Orders/order');
    await assertFails(setDoc(ref, {...order, userId: 'bob'}));
    await assertFails(setDoc(ref, {...order, paymentStatus: 'paid'}));
    await assertFails(setDoc(ref, {...order, isDemo: false}));
    await assertFails(setDoc(ref, {...order, paymentMethod: 'live-card'}));
    await assertSucceeds(setDoc(ref, order));
    await assertSucceeds(getDoc(ref));
    await assertFails(getDoc(doc(bob, 'Orders/order')));
    await assertSucceeds(setDoc(doc(alice, 'Orders/bank'), {...order, orderId: 'bank', paymentMethod: 'demo-online-banking'}));
    await assertFails(setDoc(doc(alice, 'Orders/pickup'), {...order, orderId: 'pickup', fulfilmentMethod: 'pickup'}));
    await assertSucceeds(setDoc(doc(alice, 'Orders/pickup'), {...order, orderId: 'pickup', fulfilmentMethod: 'pickup', deliveryFee: 0, totalAmount: 6.5}));
    await assertFails(setDoc(doc(alice, 'Orders/invalid'), {...order, orderId: 'invalid', fulfilmentMethod: 'teleport'}));
    console.log('11 demo-order security checks passed.');
  } finally { await env.cleanup(); }
})().catch(error => {console.error(error.message); process.exitCode = 1;});
