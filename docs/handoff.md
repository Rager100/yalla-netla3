# Handoff log (Claude ⇄ ChatGPT)

Newest entry on top. Each AI adds one entry when it finishes a piece of work.

Template:

```
## YYYY-MM-DD · who (Claude / ChatGPT) · short title
- Done:
- Database changes (migration file + applied to live? yes/no):
- Not done / next:
- Watch out:
```

---

## 2027-01-01 · Claude · Four ideas shown, none applied
- Done: `docs/ideas.md` lists every idea shown to the owner and its status. The drawings are in
  `docs/ideas/2027-01-01.patch`. A daily task (13:26 Baghdad) adds new ones.
- Not done / next: apply only the numbers the owner approves, then finish them (English, tests).
- Watch out: do not apply the patch as it is. `vote_demo.dart` is a drawing with example names.

## 2027-01-01 · Claude · Home page grouped by kind
- Done (arrangement A, approved by the owner): Prime Padel on top, then «أكل وقهوة», «رياضة ولعب»
  and «صحة وعناية». Each venue shows once. The order itself is settings only.
- Fixed in the app: with fixed cards in "nearby", the choice buttons (coffee, dinner, play) and the
  area did nothing. They now take over that row (`explore_screen.dart`, test added). 97 tests pass.
- TestFlight #34 (`57737b5`) has that fix. Uploaded without errors, not tried on an iPhone here.
- Database changes: `20270101190000_home_by_kind.sql`, applied live. The old layout is in
  `private.backup_20270101_home_layout`.
- Watch out: these rows hold chosen cards, so a new venue must be added to its row in edit mode.

## 2027-01-01 · Claude · Imported places taken out of the app
- Done (owner: "the places I didn't add"): the 29 Zayouna places imported from OpenStreetMap are
  hidden. Seven venues are visible. App Store pictures 1 and 4 retaken.
- Database changes: `20270101180000_hide_imported_places.sql`, applied live.
- Not done / next: casper-gambinis has a registered owner, who has no dashboard while it is hidden.
- Watch out: do not import places in bulk again. Add a venue only when the owner asks for it.

## 2027-01-01 · Claude · Last sample venue removed, TestFlight #33 uploaded
- Done: `rooftop-zayouna` deleted at the owner's request; no `is_demo` venue is left. #33
  (`c183c73`) uploaded without errors.
- Database changes: `20270101170000_remove_last_sample_place.sql`, applied live.
- Not done / next: App Review's owner account has no venue now. Link it to a real venue, with that
  venue's agreement, before replying to Apple, and fill in its name in `review-reply.md`.
- Watch out: older migrations still seed the sample venues on a new database; the later ones remove them.

## 2027-01-01 · Claude · Full walk-through, only real content, Mulino added
- Done (owner: "remove everything fake" and a full user test):
  - Fixed: a link from one venue to another kept the first venue's reviews and menu; photos were a
    grey box on Ask cards (infinite width); "99 Grill" read "Grill 99" in Arabic text.
  - Removed: invented plan times (19:00/21:00), the stock river picture on venues without photos,
    guessed `$` levels, the "win 15%" monthly prize, the home offers row while no offer is live
    (edit mode still shows it, with the reason). App Store pictures are real screens now.
  - `supabase/tests/journey.sql`: guest and owner from sign-up to account deletion.
  - `20261221100000_admin_panel.sql` was live but missing from the repository; recovered.
- Database changes: `20270101150000_real_content_only.sql`, applied live. Nullable
  `places.price_level`, five sample venues deleted, wrong "Karrada" home card removed, Mulino
  (Yarmouk) added, "verified visit" now needs a marked arrival. Backups: `private.backup_20270101_*`
  and `private.backup_20261220_demo_*`.
- Not done / next: `idara/` changes (price "not set", no stock picture) need publishing to
  outly-idara. Live sign-in was not used for the test: rules were tested on a local database and
  the signed-in screens with a stand-in session.
- Watch out: The reward
  perks (10%, 15%, invitations) still have no venue agreement behind them.

## 2027-01-01 · ChatGPT · Search-only map and center Ask tab
- Done: Map search floats by itself. The draggable results panel owns Discover, Saved,
  venue categories, area and contextual filters. Ask is tab 3 of 5 with its own navigator.
  Reduced blur and transition work, reused Google tile layers and cached marker groups across pans.
  Added compact RTL coverage for the tab, filter placement and marker layer reuse.
- Database changes: none.
- Not done / next: TestFlight only. Profile transitions, panning and zoom on a physical iPhone.
- Watch out: Keep the native iOS tab symbols and fallback tabs in branch order. The map
  groups pins at quarter zoom intervals and preserves the selected place as group anchor.

## 2027-01-01 · Claude · TestFlight #31 uploaded, builds no longer use up certificates
- Done: #30 failed because automatic signing made a new development certificate on every run
  and the Apple account reached its limit. `testflight.yml` now archives without Apple signing,
  signs only at export, checks that Sign in with Apple is in the signed app, then uploads.
  No certificate was revoked. #31 (`6709f65`) uploaded without errors.
- Database changes: none.
- Not done / next: Apple requires the iOS 27 SDK (Xcode 27) for uploads from April 2027.
  Change `runs-on` in `testflight.yml` before then.
- Watch out: do not bring back `CODE_SIGN_STYLE=Automatic` in the archive step.

## 2027-01-01 · ChatGPT · Google Maps short links
- Deployed idara/api/resolve.js to outly-idara. Requests require a signed-in app admin. Only Google Maps short codes are expanded, using the first redirect.
- No database or mobile changes. Tested mocked responses and live unauthenticated rejection. A signed-in test with a real link remains.
- Build 31 already dispatched from 6709f65, no additional dispatch.

## 2027-01-01 · Claude · Edit mode for the app's owner, four tabs, Ask in the search bars
- Done (owner: "لوحة الادارة اريد كلشي يتعدل بيها ... كانما زبون لكن اقدر اعدل كلشي"):
  - Edit mode (`app/lib/screens/admin/edit_mode.dart`, `AppState.touring/editing`): the admin
    walks through the app as a guest, with lime edit buttons in place. It starts from
    the account page or the administration page. Guests never see it.
  - Home (`screens/user/home_edit.dart`): move, hide, rename, fill and add rows; headline
    and search hint; hidden places. Place page: info, offers, events, menu, replies, delete a
    review. Any venue's dashboard: `/owner?venue=ID`.
  - Page texts live in `lib/l10n/copy.dart`; the owner's own are in
    `app_settings.data.texts[key] = {ar, en}`. New text on Map, Ask, Rewards or the levels
    goes there, not in `tr()`. Rows and cards also take `title_en`, `subtitle_en`, `action_en`.
  - Venue owners can now edit an offer, event or menu item, not only add and delete.
  - Tab bar is Home, Map, Rewards, Profile (owner: "اسال اوتلي خلي بداله المكافأت"). Ask is a
    button inside the Home and Map search bars. This replaces the older tab bar notes.
  - The seven approved suggestions: staff desk, arrival confirmation, copy invite code, court
    booking title, honest "Top rated" title and the open pill in dark mode.
- Database changes: `20270101120000_admin_full_edit.sql`, **applied**.
- Not done / next: not tried on a real iPhone.
- Watch out: every settings form calls `freshSettings()` first and `saveSettings()` changes the
  newest copy. Keep both, or an edit can wipe cards saved elsewhere. Not editable on purpose:
  point amounts and the booking level (the database enforces them), guests' review words,
  the four categories.

## 2026-12-25 · Claude · Review points once per place
- Done (owner: "سد ثغرة التقييم"): a review written again for the same place gives no
  new points; only a photo or video that was missing before still counts. The app
  shows the amount the database really gave.
- Database changes: `20261225150000_review_points_once.sql`, **applied**.

## 2026-12-25 · Claude · Points for attended bookings and invites
- Done (owner: "ضيف الناقص من الصورة", then "كمل النقاط"):
  - The four earn cards are the image's own: dine, book activities, invite friends,
    special offers. Reviews, photos and videos are under "View All Ways".
  - Venues get a "الزبون وصل" button on confirmed bookings from the booking day.
    Last night's stay in the list until marked. The guest gets 20 points.
  - Invite sheet (`app/lib/widgets/invite_sheet.dart`): share my friend code; accounts
    up to 14 days old can enter a friend's code. The friend gets 20 points when the new
    member first earns points, up to 10 a month.
  - Sheets opened inside a tab keep their last button above the tab bar.
- Database changes: `20261225120000_booking_and_invite_points.sql`, **applied**. Points are
  given only by `booking_attended()` and the ledger trigger, never by the app.
- Not done / next: "1 Free Padel Hour" needs a deal with a venue.
- Owner's decision: no "Add Place" button. The tab bar stays as it is.

## 2026-12-25 · Claude · Rewards page drawn exactly from the owner's image
- Done (owner: "اريد نفس التصميم مال صورة بالضبط يعني بدون تغيير"):
  - `app/lib/screens/user/rewards_screen.dart`: same order, sizes, colours and
    icons as the image, on plain cream. Do not restyle it.
  - Shared header (navy logo, sharp star, bell), lime pen stroke under titles and
    the tab bar icons follow the images too. The tab bar stays glass, with Ask Outly.
  - Points history moved to `/rewards/history` (tap the balance).
- Database changes: none.
- Not done / next: see the entry above.
- Watch out: points are not spent; a reward opens at a points level.

## 2026-12-25 · Claude · Rewards tab instead of Saved
- Done (owner: "اريد واجهة الريورد بدال المفضله"):
  - Tab bar: Home, Map, Ask Outly, Rewards (`/rewards`), Account. The page is
    `RewardsScreen` in `account_pages.dart`; guests see it with a sign-in card.
  - Saved places and trips moved to `/account/saved`, opened from Account.
    `/trips` and `/account/wallet` redirect to the new addresses.
  - Pages opened from Rewards live under `/rewards/...`, so back returns there.
- Database changes: none.
- Not done / next: nothing.
- Watch out: do not push an `/account/...` page from another tab.

## 2026-12-25 · Claude · The images' lettering, and Google's map
- Done (owner: "والخطوط يعني مثل الصورة اريدها", "وبدال الاوبن ستريت خلي كوكل ماب"):
  - Lettering follows the owner's images. Titles, venue names and big numbers:
    DM Serif Display, with Noto Naskh Arabic for Arabic. All other text: Figtree,
    with Vazirmatn for Arabic. Use `Txt.*` (venue names: `Txt.name`), never a
    bare font name or `w800`/`w900`: the serif has one weight.
  - Maps use Google (Map Tiles API) through `BaseMap` and `MapCredit` in
    `app/lib/widgets/yalla_map.dart`; the session and colours are in
    `app/lib/services/google_tiles.dart`. Pins and cards are unchanged.
  - The key is the GitHub secret `GOOGLE_MAPS_KEY`, used by `testflight.yml`.
    Without it, or when Google refuses it, the map shows OpenStreetMap.
- Database changes: none.
- Not done / next: the owner creates the key (steps in README). It has only been
  tested against a stand-in server, not with a real key. When it is live, change
  the map lines in `marketing/app-store/review-reply.md`.
- Watch out: never remove the "Google Maps" text on the map, never save tiles
  for offline use, and never commit the key.

## 2026-12-25 · Claude · The owner's five screens and glass everywhere
- Done (approved by the owner: "طبق الصور ع تيست فلايت", glass on every screen,
  field and card):
  - Place details, map, Ask Outly, reviews and rewards follow the owner's five
    reference images. Do not redesign or simplify them.
  - Glass comes from one place: `glassBox()`, `GlassBackdrop` and
    `showGlassSheet()` in `app/lib/widgets/glass_surface.dart`, colours in
    `AppColors.glass*`. Use them for every new card, field and sheet.
  - Language switch in Settings (Arabic / English, saved as `language`). Every
    new text needs both: `tr('...')` plus a line in `lib/l10n/en.dart`, or
    `isEn ? '...' : '...'`.
  - `/review` is a pushed page with a back button, no longer a tab branch.
  - `health_beauty` is its own category (salons, pharmacies), no longer counted
    as restaurants. Unknown categories fall back to `entertainment`.
  - Ask Outly on the device answers with the exact kind asked for
    (`kindMatches` in `logic.dart`), thumbs up saves, thumbs down asks again.
- Database changes: none.
- Not done / next:
  - Google Maps instead of OpenStreetMap still waits for the owner's API key
    (GitHub Secrets, restricted to the bundle id). Never ask for it in chat.
  - Venue names, types, areas and tags are stored in Arabic only, so they stay
    Arabic in the English app.
  - No live offers yet: the rewards page shows the level benefits until some exist.
- Watch out:
  - Points are never spent: write "من 500 نقطة", not a price in points.
  - Reference photos for the benefits are in `app/assets/perks/`.

## 2026-12-25 · Claude · Layout proposal (NOT approved yet), Zayouna visit list
- Done:
  - Layout proposal v1 (name plaques, brown tiles) was REJECTED by the owner:
    looked AI-made, stiff, wrong colours. Do not use it.
  - Layout proposal v2, waiting for approval: keep the owner's own Outly
    design (the five reference images of 2026-12-14 and the current home
    sections) and only align edges, card widths and gaps. Beige tiles for
    venues without photos, navy from the reference images.
  - `marketing/leads/zayouna.md`: venues to visit, one group per day.
  - Layout proposal v3 (simplified) REJECTED: the owner prefers their own five
    reference screens (place details, map, ask, reviews, rewards). Follow those
    screens as drawn; do not simplify or redesign them.
- Database changes: none. App code: none.
- Not done / next:
  - Do NOT apply v1, v2 or v3 (the reference screens were approved later, see above). Never replace sections or
    elements the owner already fixed.
  - The owner wants Google Maps or Mapbox instead of OpenStreetMap
    (`app/lib/widgets/yalla_map.dart`). Recommended: Google Maps. Needs an API
    key from the owner, restricted to the bundle id and kept in GitHub Secrets.
- Watch out:
  - (Fixed above) Search bug: a venue with category `health_beauty` is counted as a
    restaurant, because `PlaceCategory.parse` falls back to `restaurant`.

## 2026-12-21 · Claude · Prime Padel data, TestFlight 22, this file
- Done:
  - Filled the venue «Prime Padel» (zayouna) in the live database: 6 photos,
    hours 12:00–03:00 daily, phone and WhatsApp, highlights, and court prices
    as menu items (day/night, 1 h / 2 h, 10-hour prepaid package).
  - Started TestFlight build 22 from commit 38cce4f (includes ChatGPT's home
    feed editing, team management and multi-stop plans).
  - Added `AGENTS.md`, `CLAUDE.md` and this log.
- Database changes: data only (no schema change), no migration file needed.
- Not done / next:
  - `ANTHROPIC_API_KEY` is not set in Supabase secrets, so the in-app assistant
    falls back to the basic search. The owner must add it.
  - Booking works only for real venues linked to an owner account; none are yet.
- Watch out:
  - The live database has a migration named `admin_panel` (applied 2026-12-21)
    that is NOT in `supabase/migrations/`. Whoever wrote it should add the file
    so the repository matches the database.

## Earlier (summary)
- Claude: full venue editing for owners and the admin (`20261221090000_venue_full_edit.sql`),
  smarter offline assistant search, step-by-step guide in `marketing/guides/`,
  fixed owner-account creation (password length) in `create-venue-owner`.
- ChatGPT: «Outly» redesign, report/block moderation, separate workspaces
  (`20261220120000_separate_workspaces.sql`), admin panel in `idara/`,
  editable home feed, multi-stop plans.
