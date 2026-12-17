# Task: add "Report" and "Block" for user reviews (App Store Guideline 1.2)

Apple requires apps with user-generated content to have: (1) a way to report offensive content,
(2) a way to block abusive users, (3) a promise to act on reports within 24 hours, (4) contact info.
This app (Flutter + Supabase, Arabic/English) has user reviews (text, photo, video) but none of this yet.

## Project facts (read before coding)
- Work on the LATEST branch on GitHub: `claude/zen-galileo-owo55s` (repo Rager100/yalla-netla3). Pull it first; do not work from an older local copy.
- Folder: `app/` (Flutter). Backend: Supabase, SQL migrations in `supabase/migrations/` (name them `YYYYMMDDHHMMSS_name.sql`,
  later than the newest file there). Apply migrations to the real database only after reading them twice; do not drop data.
- All visible text goes through `tr('arabic text')` / `trf('... {0}', [x])` from `lib/l10n/tr.dart`. Arabic text is the key.
  Every new string needs an English line in `lib/l10n/en.dart` (same key, same `{0}` placeholders).
- Review list UI: `lib/screens/user/place_screen.dart` (`_ReviewTile`). Reviews are loaded in
  `lib/services/supabase_service.dart` (`reviewsFor`). Also reviews appear in `account_pages.dart` (my reviews) and the owner dashboard (`owner_screen.dart`).
- Sheets/dialogs helpers: `lib/widgets/yalla_sheets.dart` (`showAppSheet`), `lib/widgets/yalla_widgets.dart` (`confirmDestructive`, `toast`, `requireSignIn`, `InlinePage`).
- Settings page: `SettingsScreen` in `lib/screens/user/account_pages.dart`. Routes in `lib/main.dart`.
- Existing tables: `reviews(id, place_id, user_id, author_name, rating, body, photo_path, video_path, created_at, ...)`,
  `profiles(id, display_name, points, is_admin, ...)`. Row Level Security is ON everywhere: keep it that way.
- Only signed-in users review. Admin = `profiles.is_admin` (see `private.require_admin()`).
- Icons come from `lib/theme/app_icons.dart` (`AppIcons.*`). Colours/fonts from `lib/theme/yalla_theme.dart`. Don't hard-code colours.

## Database (new migration)
1. `content_reports(id uuid pk, reporter_id uuid default auth.uid(), review_id uuid references reviews on delete cascade,
   reason text check in ('spam','offensive','false','other'), details text (max 500), status text default 'open' ('open','actioned','dismissed'),
   created_at, handled_at)`. Unique (reporter_id, review_id). RLS: insert only by the reporter for themselves, select own rows only,
   no update/delete by users. Admins read/update via a security-definer RPC (`admin_reports()`, `admin_handle_report(id, action)` where action
   'remove' deletes the review and marks actioned, 'dismiss' marks dismissed). Use `private.require_admin()`.
2. `user_blocks(blocker_id uuid default auth.uid(), blocked_id uuid, created_at, primary key (blocker_id, blocked_id))`,
   check blocker <> blocked. RLS: users insert/delete/select only their own rows.
3. Hide blocked users' reviews from the blocker: either filter in the query (`not in (select blocked_id from user_blocks where blocker_id = auth.uid())`)
   or via a view/RPC. Also hide a blocked user's replies/profile data wherever shown (friends list, leaderboard).
4. Blocking also removes any follow relationship between the two.
5. Test with SQL impersonation (`set local role authenticated; select set_config('request.jwt.claims', ...)`) inside a transaction that is rolled back:
   user can report once, cannot read others' reports, cannot block self, blocked user's review disappears for the blocker only,
   non-admin cannot call admin_* functions.

## App (Flutter)
1. On every review (place page, and anywhere else reviews are listed), a "..." menu with: **Report** and **Block <name>** (not shown on your own review).
   Signed-out users get the existing sign-in prompt (`requireSignIn`).
2. Report flow: sheet with 4 reasons + optional details, send, then toast "Thanks, we'll review it within 24 hours".
3. Block flow: `confirmDestructive` ("Block <name>? You won't see their reviews."), then the reviews list refreshes immediately.
4. Settings > new section "Blocked users": list with an Unblock button. Empty state text.
5. Admin screen (`lib/screens/admin/admin_screen.dart` or a new page linked from it, visible only when `profile.isAdmin`): list open reports
   (review text, reporter, reason) with "Remove review" and "Dismiss".
6. Add to the place review area and Settings a short line: "Report abusive content: tap ... on a review. We act on reports within 24 hours."
   plus a "Contact us" row using `AppConfig.supportEmail` (already used for Help & support).
7. Models + repository methods in `lib/models/models.dart` and `lib/services/supabase_service.dart`. Keep naming consistent with existing code.

## Quality bar
- `flutter analyze` must show no errors/warnings (info-level deprecations already exist, ignore those). `flutter test` must pass; add unit tests for any new pure logic.
- Arabic and English must both look right (English is left-to-right): test with the language switch in Settings.
- Add an integration screenshot test like `app/integration_test/design_tour_test.dart` for the report sheet and the blocked users page if you can run a simulator.
- Do not touch unrelated screens, do not change the visual design, do not add new packages unless unavoidable.
- Summarise: files changed, the migration SQL, what you tested and how.
