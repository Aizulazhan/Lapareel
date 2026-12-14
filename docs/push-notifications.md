# Push notifications

The app registers a device token after sign-in and requests notification permission.
The Cloud Functions in `functions/push-notifications.js` send alerts for follows,
likes, comments, shares and completed moderation. Android uses the device's default
sound on the Lapareel activity notification channel.

To activate activity pushes, enable billing for Firebase project `lapareel`, then deploy:

```powershell
firebase deploy --only firestore:rules,functions:food-moderation:notifyVideoLike,functions:food-moderation:notifyComment,functions:food-moderation:notifyShare,functions:food-moderation:notifyFollow,functions:food-moderation:notifyCommentLike,functions:food-moderation:notifyVideoStatus --project lapareel
```

Rebuild and install the app, sign in, and allow notifications. Test with two
accounts on separate phones. A notification tap currently opens the app rather
than navigating directly to the related video. Users can adjust notification
sound and permissions in their phone settings.

iOS also requires an Apple Developer account, Push Notifications capability,
and an APNs authentication key configured in Firebase. Verify on a physical iPhone.
Push tokens are removed on normal sign-out; if sign-out occurs while offline,
the server may retain that token until it becomes invalid.
