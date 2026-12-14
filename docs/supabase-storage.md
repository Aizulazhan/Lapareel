# Temporary Supabase Storage for Lapareel

The Flutter app now defaults to Supabase for new video and profile-photo uploads.
Firebase Authentication and Firestore still hold accounts, profiles, follows and
video metadata. No existing files or database documents are migrated.

Project: https://ddgwxguxxbbtcqyilcpj.supabase.co

## One-time dashboard setup

1. In this Supabase project's Authentication settings, add a Third-Party Auth
   integration for Firebase project ID `lapareel`.
2. In the Supabase SQL Editor, run `supabase/storage.sql`. This creates
   `lapareel-videos` and `lapareel-profiles` with owner-only upload permissions.
   These buckets are public for playback: anyone who has a file URL can view it.
   Use non-sensitive test media. Do not add anonymous upload policies.
   If either bucket already exists, check its public flag, size and MIME settings;
   the script deliberately does not overwrite existing bucket settings.
3. Rebuild the app after applying these rules. Every registered Firebase user
   can upload immediately after signing in; no manual role assignment is needed.

Firebase tokens without a custom role use the Postgres `anon` role. The policies
therefore cover both `anon` and `authenticated`, but require a verified Firebase
JWT from project `lapareel`, a non-anonymous sign-in provider, a non-empty subject,
and an object folder matching that subject. A publishable key alone cannot upload.
Existing accounts with `role: authenticated` continue to work.

The old scripts in `scripts/storage-auth` are legacy administrator utilities;
they are no longer required for upload access. Do not put admin credentials in
the app. The Firebase Third-Party Auth integration must remain enabled in Supabase.

## Run and test

```powershell
cd C:\Lapareel
flutter pub get
flutter run
```

- Sign in to a registered account; record or select a short MP4/MOV below 50 MB.
- Publish and verify playback from the feed and both profile views.
- Change the profile photo and verify it appears in a follower list.
- Register a fresh account without custom claims and verify that uploading works.
- Requests with only the publishable key, an anonymous Firebase login or another user's folder must be denied.
- In Supabase, verify files appear in the correct bucket under the Firebase UID.
- A second user's token must not be able to upload into the first user's folder.

The free plan currently includes 1 GB of storage, with a 50 MB per-file limit and
separate bandwidth limits. The app caps photos below 5 MB and videos below 50 MB
in Supabase mode. Recording time does not guarantee a small enough file.
Uploads use the standard API; Supabase recommends resumable uploads above 6 MB
for unreliable connections. The Supabase upload indicator is indeterminate until
the server confirms success. Keep trial clips small.

Deleting a video post currently removes its Firestore entry, not its stored file.
To recover free trial space, delete unused files in the Supabase Storage dashboard.

## Switch new uploads back to Firebase

Enable Firebase Storage billing and deploy the project's storage rules, then:

```powershell
flutter run --dart-define=STORAGE_PROVIDER=firebase
# For a release build:
flutter build apk --dart-define=STORAGE_PROVIDER=firebase
```

This restores the 100 MB video limit for new Firebase uploads. Use the same define
for your iOS build. Hot reload cannot change compile-time configuration; rebuild.
Existing Supabase URLs keep working while that project and its files remain
available. Switching the flag does NOT copy old media to Firebase. Before deleting
the Supabase project, copy any test media you want to retain and update its stored
URLs in Firestore and the profile photo URLs in Firebase Auth.

Optional build overrides: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`. Only use a
publishable key or legacy anon key. Unknown providers and privileged keys fail
validation instead of silently falling back to another backend.

References:
- https://supabase.com/pricing
- https://supabase.com/docs/guides/auth/third-party/firebase-auth
- https://supabase.com/docs/guides/storage/uploads/file-limits
- https://supabase.com/docs/guides/storage/security/access-control
- https://supabase.com/docs/guides/storage/uploads/standard-uploads
