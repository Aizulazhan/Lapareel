> Manual approval is now active. AI review is disabled. See [admin setup](manual-video-review.md). The AI instructions below are historical.

# Food-only home feed

For a trial without Firebase Blaze, use the [local checker](local-food-review.md).
The cloud deployment steps below are optional for local testing.

This implementation is not active until the backend, rules, indexes, storage
policies and updated app are deployed. No API credentials belong in Flutter.

Uploads start with `moderationStatus: pending`. `reviewFoodVideo` claims a
10-minute lease, downloads only an exact owner/video path from the configured
Supabase project or Firebase bucket, then submits the video to Gemini's Files
API. It samples the video at 1 FPS and checks visual content across the clip.
It does not trust the title, caption or instructions embedded in the video.

- `approved`: food/drinks/ingredients/cooking with confidence >= 0.85.
- `rejected`: non-food with confidence >= 0.90.
- `review`: uncertain, malformed, unsupported, or repeatedly failed processing.
- `pending` / `processing`: never eligible for Home.

These confidence cutoffs are initial heuristics, not calibrated accuracy
guarantees. Test representative local food, cooking, drinks, dark footage,
non-food clips, mixed scenes and rapid cuts before launch. Frame sampling can
miss brief appearances. This feature checks food relevance, not all other
content-safety policies. It uses a pretrained model; no custom model has been
trained on your users' uploads.

All Home service queries (For You, Following and user-filtered feeds) require
approval. Existing videos without a decision are excluded until checked.
Videos remain visible on profiles, as this is a Home eligibility filter.
Owners can tap their profile tile's status to see the reason.

## Activate

1. Enable billing for Firebase Cloud Functions and obtain a Gemini API key with
   access to `gemini-3.8-flash` (or configure another video-capable model).
2. From the repository root, install the server packages and securely set the
   secret using the interactive CLI. Do not paste a key into chat or source:

   ```powershell
   npm ci --prefix functions
   firebase functions:secrets:set GEMINI_API_KEY --project lapareel
   ```

3. In Supabase's SQL editor, apply `supabase/food-moderation.sql` after the
   existing `supabase/storage.sql`. It blocks client overwrites and deletion of
   video objects, including delete/recreate bypasses. Administrative cleanup
   still uses privileged server credentials. Deploy `storage.rules` too if
   using Firebase Storage; they enforce the same immutability.
4. Deploy the function and indexes first. Ensure the indexes have finished
   building before releasing the app:

   ```powershell
   firebase deploy --only functions:food-moderation,firestore:indexes --project lapareel
   firebase deploy --only firestore:rules --project lapareel
   # Only if Firebase Storage is enabled:
   firebase deploy --only storage --project lapareel
   ```

   The function defaults to `asia-southeast1`, the existing Supabase origin and
   `gemini-3.8-flash`. Optional environment parameters are `FOOD_REVIEW_MODEL`
   and `VIDEO_SUPABASE_ORIGIN`. Configure these in `functions/.env.lapareel` or
   at deployment, never in the Flutter app. Firebase uses its runtime service
   account for Firestore access and Secret Manager for the API key.
5. Release the updated app. Older clients cannot upload without the required
   pending status once the new rules are deployed; coordinate the release.
   Older builds with unfiltered feed queries can still show unchecked videos,
   because profile-readable `Videos` are intentionally not private. Require
   the updated app version for the food-only Home experience.
6. Use administrator Application Default Credentials to queue existing videos:

   ```powershell
   node functions/admin-review.js queue-legacy
   ```

   This scans all videos and queues only documents without a status. There is
   no automatic grandfathering. Old external video links or storage paths that
   do not match the owner/video upload path go to manual review. This can leave
   Home empty temporarily, and queued videos incur AI processing usage.
7. Verify on a device: a food clip becomes approved and appears in Home; a
   non-food clip stays out; an uncertain/failed clip stays out with a status;
   the uploader can still view/delete their upload on their profile. Test the
   live API's accuracy and latency before treating this as production-ready.

## Administrator review

Use a trusted admin environment with Application Default Credentials. Review
the actual complete video before approving; the note is visible to the owner.

```powershell
node functions/admin-review.js list
node functions/admin-review.js approve VIDEO_ID "Food preparation confirmed by review."
node functions/admin-review.js reject VIDEO_ID "This video does not show food-related content."
node functions/admin-review.js retry VIDEO_ID
```

Retry resets the attempt count. Requeue a stuck `processing` or `review` video;
an already `pending` video is already queued. Backend retries handle transient
errors, with at most three claims before moving to manual review. Duplicate
events do not overwrite final decisions; deleted videos are not recreated.
There is no in-app moderator dashboard in this version.

## Data and operations

Only the server can change moderation status, evidence, confidence or attempts.
Clients cannot replace the video URL after submission. AI evidence is capped
at 1,000 characters and is stored separately from the user-facing explanation.
Gemini receives video bytes for review. Uploaded review files are deleted after
processing when possible; provider expiry handles interrupted cleanup. Keep
the API key in Secret Manager and include AI processing in the app's upload
disclosure. Concurrency is capped at three workers; monitor the review queue,
provider quota, costs and failures in Firebase/Cloud Logging.

## Local verification

```powershell
npm test --prefix functions
flutter test test/video_moderation_test.dart test/follow_test.dart test/upload_screen_test.dart
firebase emulators:exec --only firestore --project demo-lapareel --config firebase.test.json "node test/firestore/moderation_rules.cjs"
firebase emulators:exec --only firestore --project demo-lapareel --config firebase.test.json "node functions/test/worker-emulator.cjs"
```

Tests use mock AI responses and the Firestore emulator; they do not measure
real model accuracy. Live verification requires a configured API secret.

API references: [Gemini video understanding](https://ai.google.dev/gemini-api/docs/generate-content/video-understanding),
[Files API](https://ai.google.dev/gemini-api/docs/files), and
[Firebase event retries](https://firebase.google.com/docs/functions/retries).
