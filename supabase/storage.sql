-- Run in the Supabase SQL Editor for ddgwxguxxbbtcqyilcpj.
-- These two trial buckets are PUBLIC: anyone with a file URL can read it.
-- Writes require a verified Firebase token from the lapareel project.
-- Firebase tokens without a custom role map to the Postgres anon role.
-- This is NOT anonymous upload access: every write must still match the
-- verified Firebase issuer, audience, registered sign-in provider and UID.
begin;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('lapareel-videos', 'lapareel-videos', true, 52428800, array['video/mp4','video/quicktime']),
  ('lapareel-profiles', 'lapareel-profiles', true, 5242880,
    array['image/jpeg','image/png','image/webp','image/heic','image/heif'])
on conflict (id) do nothing;

-- Drop only policies owned by this setup so it can be rerun safely.
drop policy if exists "lapareel_media_insert" on storage.objects;
create policy "lapareel_media_insert" on storage.objects for insert to anon, authenticated
with check (
  bucket_id in ('lapareel-videos', 'lapareel-profiles')
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/lapareel'
  and auth.jwt()->>'aud' = 'lapareel'
  and coalesce(auth.jwt()->>'sub', '') <> ''
    and coalesce(auth.jwt()->'firebase'->>'sign_in_provider', 'anonymous') <> 'anonymous'
    and (storage.foldername(name))[1] = auth.jwt()->>'sub'
);

-- Restrict these buckets even if another permissive policy exists.
drop policy if exists "lapareel_media_owner_guard" on storage.objects;
create policy "lapareel_media_owner_guard" on storage.objects as restrictive
for all to public
using (
  bucket_id not in ('lapareel-videos', 'lapareel-profiles') or (
    auth.jwt()->>'iss' = 'https://securetoken.google.com/lapareel'
    and auth.jwt()->>'aud' = 'lapareel'
    and coalesce(auth.jwt()->>'sub', '') <> ''
    and coalesce(auth.jwt()->'firebase'->>'sign_in_provider', 'anonymous') <> 'anonymous'
    and (storage.foldername(name))[1] = auth.jwt()->>'sub'
  )
)
with check (
  bucket_id not in ('lapareel-videos', 'lapareel-profiles') or (
    auth.jwt()->>'iss' = 'https://securetoken.google.com/lapareel'
    and auth.jwt()->>'aud' = 'lapareel'
    and coalesce(auth.jwt()->>'sub', '') <> ''
    and coalesce(auth.jwt()->'firebase'->>'sign_in_provider', 'anonymous') <> 'anonymous'
    and (storage.foldername(name))[1] = auth.jwt()->>'sub'
  )
);
commit;
