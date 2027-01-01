-- Public member discovery and member-visible follow connections.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  user_id uuid unique references auth.users(id) on delete cascade,
  display_name text not null default 'Singer',
  bio text not null default '',
  avatar_url text,
  updated_at timestamptz not null default now()
);
alter table public.profiles add column if not exists user_id uuid references auth.users(id) on delete cascade;
alter table public.profiles add column if not exists display_name text not null default 'Singer';
alter table public.profiles add column if not exists bio text not null default '';
alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists updated_at timestamptz not null default now();
update public.profiles set user_id=id where user_id is null;
create unique index if not exists profiles_user_id_unique_idx on public.profiles(user_id);
alter table public.profiles enable row level security;
drop policy if exists "Members can view public singer profiles" on public.profiles;
create policy "Members can view public singer profiles" on public.profiles for select to authenticated using (true);
drop policy if exists "Members can create own singer profile" on public.profiles;
create policy "Members can create own singer profile" on public.profiles for insert to authenticated with check (auth.uid()=user_id and auth.uid()=id);
drop policy if exists "Members can update own singer profile" on public.profiles;
create policy "Members can update own singer profile" on public.profiles for update to authenticated using (auth.uid()=user_id and auth.uid()=id) with check (auth.uid()=user_id and auth.uid()=id);

create table if not exists public.follows (
  follower_id uuid not null references auth.users(id) on delete cascade,
  followed_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followed_id),
  constraint follows_no_self_follow check (follower_id <> followed_id)
);
create index if not exists follows_followed_id_idx on public.follows(followed_id);
create index if not exists follows_follower_id_idx on public.follows(follower_id);
alter table public.follows enable row level security;
drop policy if exists "Members can view all follow connections" on public.follows;
create policy "Members can view all follow connections" on public.follows for select to authenticated using (true);
drop policy if exists "Members can follow as themselves" on public.follows;
create policy "Members can follow as themselves" on public.follows for insert to authenticated with check (auth.uid()=follower_id and follower_id<>followed_id);
drop policy if exists "Members can unfollow themselves" on public.follows;
create policy "Members can unfollow themselves" on public.follows for delete to authenticated using (auth.uid()=follower_id);
grant select, insert, update on public.profiles to authenticated;
grant select, insert, delete on public.follows to authenticated;
