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

## 2026-12-25 · Claude · Layout proposal (NOT approved yet), Zayouna visit list
- Done:
  - Layout proposal v1 (name plaques, brown tiles) was REJECTED by the owner:
    looked AI-made, stiff, wrong colours. Do not use it.
  - Layout proposal v2, waiting for approval: keep the owner's own Outly
    design (the five reference images of 2026-12-14 and the current home
    sections) and only align edges, card widths and gaps. Beige tiles for
    venues without photos, navy from the reference images.
  - `marketing/leads/zayouna.md`: venues to visit, one group per day.
  - Layout proposal v3, waiting for approval, replaces v2: the owner's five
    reference screens in Arabic, simplified for a first-time user. One filled
    button per screen, prices in dinars instead of `$$`, words instead of star
    counts, one points number, «call and book» below 250 points.
- Database changes: none. App code: none.
- Not done / next:
  - Do NOT apply v3 until the owner approves it. Never replace sections or
    elements the owner already fixed.
  - The owner wants Google Maps or Mapbox instead of OpenStreetMap
    (`app/lib/widgets/yalla_map.dart`). Recommended: Google Maps. Needs an API
    key from the owner, restricted to the bundle id and kept in GitHub Secrets.
- Watch out:
  - Search bug: a venue with category `health_beauty` is counted as a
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
