# Manual video approval

Videos start as `pending`. An administrator watches them and records an approval
or rejection. Approval needs no comment; rejection requires a preset reason. Only approved videos appear in Home. The
creator sees the status and feedback on their profile. No Gemini key is needed.

## Give an existing account admin access

Create the account through the normal app registration or Firebase Authentication
console. Copy its UID from Firebase Authentication. On a trusted workstation with
Application Default Credentials for project `lapareel`, run:

```powershell
node functions/set-admin.js FIREBASE_UID grant
```

Sign out and sign in using **Admin login** on the login screen. Admin accounts
automatically open the separate dashboard, including after app restart. Regular
accounts cannot grant themselves this role; it is a Firebase custom claim, not an
editable profile field. Admin registration is intentionally unavailable.

To remove access, run `node functions/set-admin.js FIREBASE_UID revoke`. Existing
ID tokens can remain valid until expiry (typically up to one hour).

## Activate the changes

Stop any already-running local AI checker (Ctrl+C in its terminal). New local
checker runs now refuse to process videos. Replace the existing cloud AI trigger
and publish the admin security rules:

```powershell
firebase deploy --only functions:food-moderation:reviewFoodVideo,firestore:rules --project lapareel
```

The existing trigger name is retained as a no-op so deployment replaces the
previous AI function without requiring a Gemini secret. Allow existing in-flight
cloud executions to finish before starting manual reviews. Build/install the
updated Flutter app. These commands are setup instructions; editing the source
does not change an already-deployed backend.

## Review workflow

The dashboard shows counts and searchable Pending, Approved, and Rejected lists.
Pending also includes legacy documents and submissions left in `processing` or
`review` by the earlier workflow. Oldest uploads appear first.

Open a submission, play the video, and confirm you watched it. Approve directly
without typing a comment. To reject, select one of: Non-food related, Community
guidelines violation, Inappropriate content, Spam or misleading content, or
Duplicate upload. The selected reason is visible to the creator. No free-text
comment field is shown. Decisions
can also correct the food tag using the 100-food picker. The canonical food ID,
name and category are committed in the same transaction as the decision. An
approval requires an active food from the trusted catalog, including for legacy
videos. Rejected videos can retain their existing tag if no correction is chosen.
The rules reject invented IDs and mismatched names/categories.

Decisions
record the admin UID and server timestamp. The transaction rejects stale or
already-decided submissions, and rules restrict admins to moderation and food-tag fields.
Removing an old review token also prevents an in-flight AI worker from replacing
the manual decision. Approved and rejected entries are read-only in this dashboard.

The initial dashboard streams the video collection to show exact counts and
search all submissions; add server-side pagination and aggregate counts when the
collection grows large.
