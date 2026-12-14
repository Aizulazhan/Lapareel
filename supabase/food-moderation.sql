-- Apply alongside storage.sql before enabling food moderation.
-- Block replacement of reviewed bytes, even if other permissive policies exist.
begin;
drop policy if exists "lapareel_video_no_update" on storage.objects;
create policy "lapareel_video_no_update" on storage.objects as restrictive
for update to public
using (bucket_id <> 'lapareel-videos')
with check (bucket_id <> 'lapareel-videos');
drop policy if exists "lapareel_video_no_delete" on storage.objects;
create policy "lapareel_video_no_delete" on storage.objects as restrictive
for delete to public using (bucket_id <> 'lapareel-videos');
commit;
