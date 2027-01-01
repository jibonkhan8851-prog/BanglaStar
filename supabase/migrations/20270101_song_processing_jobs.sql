-- Bangla Star automatic song preparation jobs.
-- The AI worker (speech-to-text, lyric alignment and vocal separation) is deployed separately.
create table if not exists public.song_processing_jobs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  song_title text not null check (char_length(song_title) between 1 and 160),
  source_type text not null check (source_type in ('audio','video','youtube')),
  source_path text,
  source_url text,
  status text not null default 'queued' check (status in ('queued','processing','completed','failed')),
  lyrics text,
  timed_lyrics jsonb not null default '[]'::jsonb,
  instrumental_path text,
  error_message text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists song_processing_jobs_user_created_idx
  on public.song_processing_jobs(user_id, created_at desc);
alter table public.song_processing_jobs enable row level security;
drop policy if exists "Users read own song processing jobs" on public.song_processing_jobs;
create policy "Users read own song processing jobs" on public.song_processing_jobs
  for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Users create own song processing jobs" on public.song_processing_jobs;
create policy "Users create own song processing jobs" on public.song_processing_jobs
  for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Users update own song processing jobs" on public.song_processing_jobs;
create policy "Users update own song processing jobs" on public.song_processing_jobs
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('song-processing', 'song-processing', false, 209715200,
  array['audio/mpeg','audio/mp4','audio/wav','audio/aac','audio/ogg','audio/flac','video/mp4','video/webm','video/quicktime'])
on conflict (id) do nothing;

drop policy if exists "Users upload own processing source" on storage.objects;
create policy "Users upload own processing source" on storage.objects
  for insert to authenticated with check (bucket_id = 'song-processing' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "Users read own processing files" on storage.objects;
create policy "Users read own processing files" on storage.objects
  for select to authenticated using (bucket_id = 'song-processing' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "Users delete own processing files" on storage.objects;
create policy "Users delete own processing files" on storage.objects
  for delete to authenticated using (bucket_id = 'song-processing' and (storage.foldername(name))[1] = auth.uid()::text);
