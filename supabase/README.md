# Bangla Star Karaoke — backend setup

Owner and creator: Jibon Khan.

## What is in this folder?

- `schema.sql` adds profile, follow, song-report, and owner/moderator role tables with Row Level Security (RLS).
- It is additive: it does not replace or modify the existing `songs` table or its Storage policies.

## Apply the schema

1. Open your own Supabase project dashboard.
2. Open **SQL Editor** and create a new query.
3. Copy the complete contents of `supabase/schema.sql` into the editor.
4. Review it, then run it while signed in as the project owner.
5. To grant the owner role, follow the commented **IMPORTANT OWNER SETUP** SQL at the bottom of `schema.sql`. Use the UUID belonging to your own account from **Authentication → Users**. Do not share that UUID publicly.

## Security notes

- Never put a Supabase `service_role` key, database password, or OAuth client secret in the HTML file or public repository.
- The owner role is stored server-side in `app_roles`; a browser-side flag is not an admin permission.
- This schema does not yet make the existing song approval/removal workflow owner-only. That requires inspecting and safely updating the current `songs` table policies and then wiring the app's moderation screens to those protected policies.
- Google, Facebook, phone/SMS sign-in providers and their redirect settings must be configured in Supabase Authentication before those sign-in methods can work.
- This SQL has been committed to GitHub but has **not** been run against the live Supabase project. Existing app behaviour is unchanged until it is applied.

## Song upload and release storage

- `migrations/20270101_song_upload_release_storage.sql` prepares the private per-member Upload Draft table, the `songs` audio/image bucket and authenticated upload policies. It preserves the existing `public.songs` table and adds member read/publish/delete policies only when that table and its `user_id` column exist.
- Run this migration once in the Supabase SQL Editor while signed in as the project owner. The upload/release pages cannot save files or drafts until the migration succeeds.
- The released audio is served from the public `songs` bucket because the current app uses Supabase `getPublicUrl()`. App pages still require sign-in; public bucket URLs themselves should be treated as shareable media links.
- This repository change does not execute SQL against the live Supabase project. Confirm the migration result in Supabase before testing a real upload.
