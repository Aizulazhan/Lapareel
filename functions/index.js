'use strict';
const {initializeApp} = require('firebase-admin/app');
const {onDocumentWritten} = require('firebase-functions/v2/firestore');
initializeApp();
Object.assign(exports, require('./push-notifications'));

// Retain the deployed name so deployment replaces the previous AI trigger.
exports.reviewFoodVideo = onDocumentWritten({
  document: 'Videos/{videoId}', region: 'asia-southeast1',
}, async () => {});
