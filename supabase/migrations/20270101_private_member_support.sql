-- Private in-app member support: one private ticket thread per complaint.
create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  subject text not null check (length(trim(subject)) between 3 and 160),
  message text not null check (length(trim(message)) between 3 and 5000),
  voice_path text,
  status text not null default 'open' check (status in ('open','reviewing','resolved')),
  owner_reply text,
  owner_voice_path text,
  replied_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists support_tickets_user_created_idx
  on public.support_tickets(user_id, created_at desc);
create index if not exists support_tickets_status_created_idx
  on public.support_tickets(status, created_at desc);
alter table public.support_tickets enable row level security;
drop policy if exists "Members create their own support tickets" on public.support_tickets;
create policy "Members create their own support tickets"
on public.support_tickets for insert to authenticated
with check (auth.uid() = user_id and status = 'open' and owner_reply is null and owner_voice_path is null);
drop policy if exists "Members and owner read private support tickets" on public.support_tickets;
create policy "Members and owner read private support tickets"
on public.support_tickets for select to authenticated
using (auth.uid() = user_id or public.is_bangla_star_owner());
drop policy if exists "Only owner updates support tickets" on public.support_tickets;
create policy "Only owner updates support tickets"
on public.support_tickets for update to authenticated
using (public.is_bangla_star_owner())
with check (public.is_bangla_star_owner());
-- Private voice-note storage. Object paths begin with the ticket owner's auth UUID.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('support-voice','support-voice',false,15728640,
  array['audio/webm','audio/ogg','audio/mp4','audio/mpeg','audio/wav','audio/aac','audio/3gpp'])
on conflict (id) do update set public=false, file_size_limit=15728640,
  allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Members upload own support voice notes" on storage.objects;
create policy "Members upload own support voice notes"
on storage.objects for insert to authenticated
with check (bucket_id='support-voice' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Members and owner read support voice notes" on storage.objects;
create policy "Members and owner read support voice notes"
on storage.objects for select to authenticated
using (bucket_id='support-voice' and
  ((storage.foldername(name))[1]=auth.uid()::text or public.is_bangla_star_owner()));
drop policy if exists "Owner uploads support replies" on storage.objects;
create policy "Owner uploads support replies"
on storage.objects for insert to authenticated
with check (bucket_id='support-voice' and public.is_bangla_star_owner());
