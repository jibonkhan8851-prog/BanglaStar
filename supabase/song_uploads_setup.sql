-- Bangla Star Karaoke: separate private upload drafts from released songs.
-- Run this once in Supabase SQL Editor before using Upload Draft / Release.
create table if not exists public.song_uploads (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  artist text not null,
  lyrics text not null,
  audio_url text not null,
  audio_path text not null,
  timed_lyrics jsonb,
  artist_photo_url text,
  artist_photo_path text,
  status text not null default 'draft' check (status in ('draft')),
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
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete their own song upload drafts" on public.song_uploads;
create policy "Users can delete their own song upload drafts"
  on public.song_uploads for delete to authenticated
  using (auth.uid() = user_id);

grant select, insert, delete on public.song_uploads to authenticated;
