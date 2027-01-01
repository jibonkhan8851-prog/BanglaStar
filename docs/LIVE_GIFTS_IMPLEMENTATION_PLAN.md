# Bangla Star — Live, Audio Live, Gifts & Diamonds Implementation Plan

Status: architecture and implementation requirements. This document does NOT mean the features are live or payments are enabled.

## 1. Product areas (keep separate)
- Live Video Rooms
- Audio-only Live Rooms
- Gift catalogue and animations
- Diamond wallet / recharge
- Gift earnings / redemption / withdrawal
- Live social layer: viewers, likes, comments, share, repost, copy link, For You feed, follow
- Moderation and safety controls

## 2. Live room experience
- Host can create a public, followers-only, or private/invite room.
- Room modes: video live and audio-only live.
- Start with 12 configurable guest seats; allow configuration up to 20 only after provider capacity and device/network tests pass.
- Viewer count is separate from occupied guest seats.
- Host can invite, accept, reject, mute, remove, block, and assign co-host/moderator roles.
- Host and explicitly authorized moderators can move participants between empty seats. Guests cannot move other participants.
- Support reconnect, network-quality indicators, low-bandwidth mode, room end confirmation, and graceful recovery after app backgrounding.
- No recording by default. If recording is later offered, obtain clear consent from all participants and show a persistent recording indicator.

## 3. Audio Live and Video Live
- Use a managed real-time media provider (for example LiveKit Cloud or Agora) with server-issued short-lived room tokens.
- Never place provider secret/API secret in the browser or APK.
- Audio-only mode must not request camera permission.
- Video mode requests camera only after user action.
- Require microphone/camera permission explanations, device selection where supported, mute/camera controls, echo/noise handling, and clear error/retry messages.
- Supabase Realtime Presence may show online status; it is not an audio/video transport.

## 4. Gifts and animations
- Create an original Bangla Star gift catalogue (heart, rose, flower, butterfly, tiger, bear, lion, airplane, car, rocket, crown, diamond, Doel, Shapla, Bangladesh flag and currency-note effects).
- Each gift has a stable ID, name, animation asset, sound asset, diamond price, enabled flag, and catalogue version.
- Client displays the animation only after the server confirms the gift transaction.
- Rate-limit gift sends; prevent duplicate sends with idempotency keys.
- Never represent decorative currency-note effects as real money.

## 5. Diamond and earnings rules
- Agreed display conversion: 1,000 purchased Diamonds = ৳500 BDT equivalent. This is a proposed in-app pricing rule, not a promise of exact international exchange or cash value.
- Gift earnings split: creator 70%, platform 30%, before separately disclosed gateway fees, taxes, FX and payout charges.
- Keep purchased diamonds, gift earnings, redeemed diamonds, and withdrawable cash balance in separate ledger accounts.
- Purchased diamonds are spendable for gifts; they are not directly cash-withdrawable by default.
- Gift earnings may be converted/redeemed or withdrawn only through an explicit, disclosed flow with eligibility checks and fees. Prevent double counting and circular cash-out.
- All balances are derived from an append-only server ledger. No client-side balance updates are authoritative.

## 6. Payments and withdrawals
- Use approved payment providers for each supported country and payment method.
- Card recharge and card payout are separate capabilities; never assume every card can receive payouts.
- Support local methods only after merchant onboarding, provider approval, country coverage and webhook verification.
- Do not collect or store card PAN, CVV, banking passwords, or OTP in Bangla Star.
- Verify payment webhooks server-side, validate signatures, deduplicate events, and reconcile provider settlement reports.
- Require identity/KYC and tax checks only where the chosen provider and applicable law require them; clearly explain requirements to users.
- Withdrawals need minimum threshold, fee disclosure, pending/approved/rejected states, payout reference, and support/audit trail.

## 7. Social features
- Viewer count from live provider/room presence with clear definition (unique active viewers, not inflated page loads).
- Likes and comments with spam controls, report, block, mute, and moderator removal.
- Share/copy-link uses a stable public room or release URL; expired live links show a safe ended-room page.
- Repost must identify original creator and link to original content; respect privacy and deletion.
- For You feed should rank only content the signed-in user is allowed to view and provide report/not-interested controls.
- Follow/unfollow must be idempotent and enforce one follow row per pair.

## 8. Safety, privacy and moderation
- Only authenticated users can access rooms and social content, consistent with the app's login-only policy.
- Role hierarchy: host, co-host, moderator, guest, viewer; every privileged action is checked on the server.
- Add report/block, comment filters, rate limits, anti-spam, audit logs, moderator escalation and emergency room shutdown.
- Show community rules and clear consent before joining a mic/camera seat.
- Never expose private phone numbers, payment identifiers, provider tokens, or internal moderation notes.
- Provide account-level privacy controls and a way to leave a room immediately.

## 9. Backend requirements before production
- Supabase tables with strict Row Level Security for rooms, participants, roles, gifts, transactions, ledger entries, comments, likes, reposts, follows, reports, moderation actions, payout requests and provider webhook events.
- Sensitive actions run only in trusted Edge Functions/server endpoints using service-role secrets stored server-side.
- Database transactions / RPC must atomically debit sender diamonds, create gift record, split recipient/platform earnings, and append ledger entries.
- Server validates room membership, seat ownership, role permissions, gift price, balance, idempotency key and transaction status.
- Add backups, monitoring, abuse alerts, crash reporting, load tests and multi-device/network tests.

## 10. Acceptance tests
- Two or more devices can join the same audio room; host can mute/remove; authorized moderator can move guests only into empty seats.
- Video permission is requested only for video mode; audio-only mode works without camera permission.
- Viewer count and occupied seat count remain distinct and update after disconnect/reconnect.
- Gift animation appears only once after a confirmed transaction; insufficient balance never debits.
- Duplicate webhook/event/retry never duplicates recharge, gift or payout.
- User A cannot read or modify User B's private wallet, drafts, or payout requests.
- Guest cannot view protected content; signed-out user sees only login/sign-up.
- Reports, blocks, room shutdown and audit records work under load.
- Test low-end Android devices, Bluetooth/headphones, poor networks, background/foreground, and reconnect.

## 11. External setup still required
- Choose and create a real-time media provider account; configure project/app IDs and server-side secrets.
- Choose payment providers per country (including Bangladesh and Saudi Arabia) and complete merchant onboarding/approvals.
- Configure Supabase SQL migrations, RLS policies, Edge Functions, storage assets, webhook endpoints and secrets.
- Create original gift animation/sound assets and publish a reviewed community-safety policy.
- Build and test an Android APK wrapper after the web app integration is verified.

## 12. Release gate
Do not label Live, Gifts, Diamonds, recharge, withdrawal, or moderation as complete until the backend, provider credentials, security policies, payment reconciliation, device tests and acceptance tests above pass.