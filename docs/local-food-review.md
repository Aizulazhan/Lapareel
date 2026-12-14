> AI review is disabled. Use the [manual admin dashboard](manual-video-review.md). The instructions below are historical.

# Try food review locally without Firebase Blaze

This runner uses the existing Firebase CLI administrator login on your computer
and Gemini's API. No Cloud Functions deployment, Firebase billing upgrade,
Supabase Edge Function, or service-account key is needed.

## Start

Create a Gemini API key in https://aistudio.google.com/apikey using a project
without paid Gemini billing. The default model is `gemini-3.5-flash-lite`, which
currently has a free tier for video input. Free quota and availability depend
on the account. This program cannot determine whether the key's project is
billed: a key from a paid project can incur charges. It never enables billing
or switches models automatically. Free-tier input can be used by Google to
improve products, so use your own non-sensitive test clips.

In PowerShell:

```powershell
cd C:\Lapareel
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-local-review.ps1
```

The execution-policy override applies only to this PowerShell process. Paste
the key into the hidden prompt. The launcher keeps it in process memory, passes
it to its child process, then clears/restores the environment on exit. It does
not save the key to source, a settings file or shell command history. Never
paste the key into chat.

Keep this window open and the computer awake. Existing pending videos are
checked automatically, as are new uploads. Approved videos appear in Home
without rebuilding the app. Press Ctrl+C to stop; a terminated in-flight review
can be retried when its 10-minute lease expires.

To check the current queue without calling Gemini or changing any video:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start-local-review.ps1 -Check
```

To process the current queue once and exit, use `-Once` instead.

## Behavior and limits

- One video at a time, five seconds between jobs, a queue scan every 30 seconds.
- Only pending videos and abandoned processing leases are eligible. Already
  approved, rejected and manual-review videos are not automatically reprocessed.
- AI uses the same validation, visual prompt, thresholds, transaction leases,
  and deletion protection as the cloud implementation.
- 400/401/403/404/429 Gemini errors stop the runner. Check key/model access, or
  wait for quota to reset; then restart. No automatic paid fallback.
- Network failures retain a processing lease and retry on a later scan. Three
  claimed attempts send persistent failures to manual review.
- Legacy videos without any moderation status are not silently approved or
  automatically submitted. The administrator migration remains explicit.
- This is local development, not an always-on production service. Configure
  the immutable storage policies in `food-moderation.md` before a public launch.

Dependencies were installed during setup. On another computer run
`npm ci --prefix functions` and `firebase login` first. The Windows launcher
uses the global Firebase CLI under `%APPDATA%/npm/node_modules/firebase-tools`.
For another installation, set `FIREBASE_TOOLS_PATH` to that package directory.
The local admin login must have access to the `lapareel` project.

The Gemini key remains the only required input for a live AI test. Mock tests
and a successful Firebase connection do not verify real classification accuracy.

References: [Gemini pricing](https://ai.google.dev/gemini-api/docs/pricing),
[Gemini API keys](https://ai.google.dev/gemini-api/docs/api-key).
