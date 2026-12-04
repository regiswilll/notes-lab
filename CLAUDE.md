@AGENTS.md

# notes-lab

## What the app is
A personal notes app with collections, tags and search. It runs locally with `npm run dev`.

Every signed-in-only page must verify the user's session on the server before it loads, and redirect to the sign-in page if the user is not signed in. Do not rely on the browser-side session alone.

The server check is `getClaims()` (see `requireUser()` below). This project signs tokens with an asymmetric key (ES256), so `getClaims()` checks the token signature and expiry locally. It does not send a request to the Supabase Auth server. Thus a session that is signed out on a different device, or a deleted user, passes until the access token expires (default: 1 hour). The database (RLS) also accepts the token until then. This is a known and accepted limit (decision of 2026-12-04). Do not change to `getUser()` unless a task asks for it.

## Stack
- Next.js App Router
- TypeScript
- Tailwind CSS
- Supabase via the `supabase-js` client

## Database work
- Do NOT use the Supabase MCP server. Use the Supabase CLI (`npx supabase`) for all database work.
- Tables: `notes`, `collections`, `tags`, `note_tags`. The schema is described in `docs/supabase-schema.md`.
- Every schema change goes in a migration file (`npx supabase migration new <name>`) in `supabase/migrations/`, applied with `npx supabase db push`. Never change the schema by hand in the Supabase dashboard.
- `supabase/migrations/` starts with `20261204065802_baseline.sql`, which creates the whole schema. Never edit a migration that has already been applied, the baseline included; make a new one.
- `supabase/migrations_archive/` holds the migrations from before the baseline, for history only. Don't move the files back or edit them. Its `README.md` explains why.

## Credentials
- Credentials come only from `.env.local`: `NEXT_PUBLIC_SUPABASE_URL` and the publishable/anon key.
- Never hard-code them.

## Auth & per-user data rules
- Every table holding user data (notes, collections, tags, note_tags) has a user_id column (uuid, references auth.users, default auth.uid()) and RLS enabled.
- All data access still goes through lib/db.ts, using the @supabase/ssr client so requests carry the signed-in user's session.
- Never store user data in localStorage or sessionStorage.
- Every page under /workspace checks the user on the server and redirects to the sign-in page if there is no user.

## Data access
- Every database table read and write goes through ONE helper module: `lib/db.ts`. Components and pages never query tables with Supabase directly.
- `lib/db.ts` currently has:
  - Notes: `getNotes({ tagIds, search })` (only notes with ALL the given tags; `search` matches title OR body, not case-sensitive), `getNote(id)`, `createNote()`, `updateNote(id, { title, body, collection_id })`, `deleteNote(id)` and `deleteNoteIfNeverSaved(id)`
  - Collections: `getCollections()`, `createCollection(name)`, `renameCollection(id, name)` and `deleteCollection(id)`
  - Tags: `getTags()` (with each tag's note count), `setNoteTags(noteId, names)` (reuses or creates tags, then links/unlinks them in `note_tags`), `renameTag(id, name)`, `setTagColor(id, color)` and `deleteTag(id)`

  Each returns `{ data, error }`.
- Client Components change data through Server Actions (e.g. `app/workspace/actions.ts`), which call `lib/db.ts`.
- `lib/db.ts` is server-only: it uses the server Supabase client and request cookies. Import it only from Server Components, Server Actions (`"use server"` files) and Route Handlers, never from a `"use client"` component.
- Auth is not in `lib/db.ts` yet. These files still call Supabase auth directly, through the clients in `lib/supabase/`:
  - Client Components: `login-form`, `sign-up-form`, `forgot-password-form`, `update-password-form`, `logout-button` (in `components/`)
  - Server code: `components/auth-button.tsx`, `app/auth/confirm/route.ts`
  - `proxy.ts` (via `lib/supabase/proxy.ts`) refreshes the session on each request, and sends logged-out visitors to the login page except on `/` and `/auth/*`
  - `/` is only a landing page: on the server it sends signed-in users to `/workspace` and everyone else to `/auth/login`.
  - `/workspace` is the notes app, signed-in only: sign-in and sign-up land there, and sign-out goes back to `/auth/login`. Every page under it calls `requireUser()` (`lib/supabase/require-user.ts`, which uses `getClaims()`) inside `<Suspense>` before rendering, and so does every Server Action in `app/workspace/actions.ts`. This is the real check; `proxy.ts` redirecting signed-out visitors is only a first layer, and the layout is not a check (it isn't re-run on every navigation). Never use `getSession()` for this on the server.
  - `/notes` (the old address) redirects to `/workspace`, keeping the query (`next.config.ts`).
  Leave them as they are unless a task is about auth.

## Notes app (`app/workspace/`)
- `page.tsx` is a Server Component: it reads the URL, loads data through `lib/db.ts` and renders the sidebar and the main area. `layout.tsx` adds the header (the user's e-mail and Sign out). Client pieces live in `app/workspace/_components/`; data changes go through `app/workspace/actions.ts`.
- `cacheComponents` is on (`next.config.ts`): request-time data (URL search params, cookies, database reads) is read inside `<Suspense>`.
- Page state lives in the URL, so a reload keeps it:
  - `?id=5`: the open note
  - `?saved=5`: the "saved" message
  - `?tags=1,3`: the tag filter
  - `?q=text`: the search
  - `?view=tags`: the tags list
- Build these URLs with `notesHref()` from `app/workspace/list-state.ts`. Forms send the tag filter and search as hidden fields (`ListStateFields`), so Server Action redirects keep them.
- Sidebar layout, top to bottom:
  - The search box
  - The New note, New collection and Tags buttons
  - The tag filter
  - The notes, grouped by collection, then "Uncollected"
- Small screens (below the `md` breakpoint): the tags list and an open note's editor appear just below the Tags button, above the notes. Wide screens: they appear in the main area on the right.

## Behaviour to keep
- **New notes:**
  - "New note" creates a note with a blank title straight away.
  - Saving requires a title.
  - Cancel on a never-saved note deletes it.
- **Saving:** Save stores the title, body, collection and tags together; the tags are written after the note, in a separate step.
- **Tag filter:** shows only notes that have ALL the selected tags, not any of them.
- **Search:** matches title OR body, not case-sensitive, and only within the tag filter. User text is matched literally (`%`, `_`, `*`, quotes, commas).
- **Tag names:** unique ignoring upper/lower case, so typing "work" reuses "Work". The database enforces this (unique index on `(user_id, lower(name))`); a clash raises error `23505`, which `lib/db.ts` turns into a message. New tags are only created when a note is saved.
- **Deleting:**
  - Deleting a collection moves its notes to "Uncollected".
  - Deleting a tag removes it from its notes.
  - Neither deletes notes.
- **Tag colours:**
  - Each tag has one of 8 palette colours (`tags.color`).
  - The palette and its Tailwind classes live in `lib/tag-colors.ts`.
  - `lib/tag-colors.ts` is used by the browser too (the editor and the Tags list), so it must not import server-only code (`lib/db.ts`, `lib/supabase/server`, `next/headers`). Keep it to constants and pure functions.
  - The 8 colour names are listed in 4 places, which must always match:
    - `TAG_COLORS` in `lib/tag-colors.ts`
    - the database check `tags_color_check` (created in the baseline migration; later migrations may replace it)
    - the comment on the `tags.color` column
    - the `tags` table in `docs/supabase-schema.md`
  - The baseline migration `20261204065802` also has the list, in its check and its column comment. That is a fixed historical copy: never edit it. A colour change makes a new migration instead.
  - To add, remove or rename a colour, change all of these together:
    - Make a new migration (`npx supabase migration new <name>`). It drops and re-adds `tags_color_check` with the new list, and updates the column comment.
    - Before removing or renaming a colour, the migration first moves tags that use it to a colour that stays.
    - Update `TAG_COLORS` and the colour classes in `TAG_COLOR_CLASSES`, written out in full so Tailwind finds them.
    - Update `docs/supabase-schema.md`.
  - If the lists drift apart: a colour only in the app is rejected by the database, and a colour only in the database is shown as blue.
  - New tags get the least-used colour. The colour can be changed in the Tags list.
  - Colours show on note cards, in the tag filter (soft when not selected, strong when selected), in the editor chips and in the Tags list.
- **Length limits:** collection name 100 characters, tag name 50, 20 tags per note, search 100.

## Language
- Always use ASD-STE100 (Simplified Technical English) to explain things: replies, documentation, code comments, commit messages and PR descriptions.
  - Use one word for one meaning, and keep the same word for the same thing.
  - Use short sentences: 20 words or fewer for instructions, 25 or fewer for descriptions.
  - Use the active voice. Give one instruction in each sentence, and write instructions in the imperative ("Run the migration").
  - Use short paragraphs, and use lists for steps.
  - Technical names (file names, functions, commands, error codes) stay as they are.
  - Reference: ASD-STE100 Issue 9 (15 January 2025), the international standard for Simplified Technical English. Its writing rules and dictionary of approved words are the authority. The points above are only a summary. Get the free official copy from the STE Maintenance Group at https://www.asd-ste100.org/STE_downloads.html.

## Workflow
- Build one feature at a time, on its own git branch.
- Do not add new libraries without asking first.
- Test at the end of every change, without being asked, before calling it done (not only before committing):
  - Always run `npx tsc --noEmit -p .` and `npx eslint app lib components proxy.ts`.
  - App changes: check the affected behaviour in the browser with `npm run dev`, including the "Behaviour to keep" and "UI" rules it touches.
  - Database changes: confirm the result on the database with read-only queries (`npx supabase db query --remote --read-only`).
  - Report what was tested and the result, including failures and anything that couldn't be tested. Don't call a change done while a check fails.
  - There is no automated test suite yet. Ask before adding a test library.
  - A Stop hook runs these checks automatically after each turn that changes app code. It covers only the signed-out pages. `.claude/hooks/check-changes.sh` describes what it does.

## UI
- No screen is ever blank: every empty list, empty collection, search or filter with no results, and loading state shows a friendly message.
- Note editor: ANY change in the editor (title, body, collection, tags, even text typed in the tag box) must enable the Save button, and Save must store it. Cancel discards it. Keep this for every field added later.
