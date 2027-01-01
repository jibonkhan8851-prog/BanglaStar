-- Bangla Star Karaoke: reliable upload drafts and audio storage.
-- The existing public.songs table is intentionally preserved; this migration
-- only prepares the draft table and the storage bucket used by BanglaStar.html.

create table if not exists public.song_uploads (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 160),
  artist text not null check (char_length(artist) between 1 and 120),
  lyrics text not null,
  audio_url text not null,
  audio_path text not null,
  timed_lyrics jsonb,
  artist_photo_url text,
  artist_photo_path text,
  status text not null default 'draft' check (status = 'draft'),
  created_at timestamptz not null default now()
);

alter table public.song_uploads enable row level security;

drop policy if exists "Users can view their own song upload drafts" on public.song_uploads;
create policy "Users can view their own song upload drafts"
  on public.song_uploads for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can create their own song upload drafts" on public.song_uploads;
create policy "Users can create their own song upload drafts"
  on public.song_uploads for insert to authenticated
  with check (auth.uid() = user_id and status = 'draft');

drop policy if exists "Users can delete their own song upload drafts" on public.song_uploads;
create policy "Users can delete their own song upload drafts"
  on public.song_uploads for delete to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on public.song_uploads to authenticated;

-- The app uses getPublicUrl() for released audio and artist images.
-- Upload paths start with the authenticated user's UUID:
-- <auth.uid()>/uploads/<unique-song-id>-<filename>
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'songs',
  'songs',
  true,
  209715200,
  array[
    'audio/mpeg','audio/mp4','audio/wav','audio/aac','audio/ogg','audio/flac',
    'image/jpeg','image/png','image/webp','image/heic','image/heif'
  ]
)
on conflict (id) do update
set public = true,
    file_size_limit = 209715200,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Bangla Star members upload own song files" on storage.objects;
create policy "Bangla Star members upload own song files"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'songs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Bangla Star members read own song files through API" on storage.objects;
create policy "Bangla Star members read own song files through API"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'songs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Bangla Star members replace own song files" on storage.objects;
create policy "Bangla Star members replace own song files"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'songs'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'songs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "Bangla Star members delete own song files" on storage.objects;
create policy "Bangla Star members delete own song files"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'songs'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Do not recreate or replace the existing songs table. Add the minimum
-- authenticated-member policies only when the expected legacy table/column exists.
do $$
begin
  if to_regclass('public.songs') is not null
     and exists (
       select 1 from information_schema.columns
       where table_schema = 'public' and table_name = 'songs' and column_name = 'user_id'
     ) then
    execute 'alter table public.songs enable row level security';
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='songs' and policyname='Bangla Star members read released songs') then
      execute 'create policy "Bangla Star members read released songs" on public.songs for select to authenticated using (true)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='songs' and policyname='Bangla Star members publish own songs') then
      execute 'create policy "Bangla Star members publish own songs" on public.songs for insert to authenticated with check (auth.uid() = user_id)';
    end if;
    if not exists (select 1 from pg_policies where schemaname='public' and tablename='songs' and policyname='Bangla Star members delete own songs') then
      execute 'create policy "Bangla Star members delete own songs" on public.songs for delete to authenticated using (auth.uid() = user_id)';
    end if;
  end if;
end $$;
