# Instructions for every AI working on this project (Claude, ChatGPT / Codex, others)

Two AIs work on this repository by turns: Claude and ChatGPT. The owner
passes the work between them. GitHub is the only link between the two, so
everything the next one needs must be in this repository.

## Before you start
1. `git fetch origin claude/zen-galileo-owo55s` and merge it. The other AI may have pushed.
2. Read `docs/handoff.md` from the top: the latest entry says what was done and what is left.

## Where things are
- `app/`: the Flutter app «Outly» (iOS and Android). Arabic first, English through `lib/l10n/`.
- `supabase/migrations/`: every database change, in order. Supabase project id: `ntsofsyskrftlmqruyrh`.
- `supabase/functions/`: Edge Functions (`ask`, `create-venue-owner`, ...).
- `idara/`: the web admin panel.
- `.github/workflows/`: `ci.yml` (analyze, test, builds) and `testflight.yml` (manual upload to TestFlight).

## Rules
- Work and push only on the branch `claude/zen-galileo-owo55s`. Do not force-push.
- Every database change goes in a new file in `supabase/migrations/` AND is applied
  to the live database before a TestFlight build. An app that reads a column the
  database does not have fails for every user.
- Never put keys, passwords or tokens in code, commits or this file. Keys live in
  GitHub Secrets or Supabase secrets only.
- Delete test accounts you create (`tour-...@example.com`) when you finish.
- Before pushing app code: `cd app && flutter analyze && flutter test`.
- Text the user sees is Arabic (Iraqi dialect), with an English version.

## When you finish
Add an entry at the TOP of `docs/handoff.md` (template inside), commit it with
your work, and push. Without the entry, the other AI does not know what changed.
