-- Bangla Star separate Lyrics Upload library
-- Run this once in Supabase SQL Editor.
create table if not exists public.lyrics_uploads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 160),
  artist text not null check (char_length(artist) between 1 and 120),
  lyrics text not null check (char_length(lyrics) between 1 and 30000),
  status text not null default 'published' check (status in ('draft','published')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists lyrics_uploads_title_idx on public.lyrics_uploads (lower(title));
create index if not exists lyrics_uploads_artist_idx on public.lyrics_uploads (lower(artist));
create index if not exists lyrics_uploads_user_created_idx on public.lyrics_uploads (user_id, created_at desc);
alter table public.lyrics_uploads enable row level security;
drop policy if exists "Signed-in users can read published lyrics and own drafts" on public.lyrics_uploads;
create policy "Signed-in users can read published lyrics and own drafts"
on public.lyrics_uploads for select to authenticated
using (status = 'published' or auth.uid() = user_id);
drop policy if exists "Users can upload own lyrics" on public.lyrics_uploads;
create policy "Users can upload own lyrics"
on public.lyrics_uploads for insert to authenticated
with check (auth.uid() = user_id);
drop policy if exists "Users can update own lyrics" on public.lyrics_uploads;
create policy "Users can update own lyrics"
on public.lyrics_uploads for update to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);
drop policy if exists "Users can delete own lyrics" on public.lyrics_uploads;
create policy "Users can delete own lyrics"
on public.lyrics_uploads for delete to authenticated
using (auth.uid() = user_id);
grant select, insert, update, delete on public.lyrics_uploads to authenticated;
