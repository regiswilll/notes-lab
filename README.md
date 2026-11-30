# Notes Lab

A personal notes app built with Next.js (App Router), TypeScript, Tailwind CSS and Supabase.

## What the app does

- **Notes:** write, edit and delete notes in a sidebar-and-editor layout.
- **Collections:** group notes into collections. Deleting a collection keeps its notes, which move to "Uncollected".
- **Tags:** add tags to notes. Each tag has a colour from a palette of 8, and can be renamed, recoloured or deleted from the Tags list.
- **Search and tag filter:**
  - Search matches a note's title or text and ignores upper/lower case.
  - The tag filter shows only notes that have *all* of the selected tags.
  - Search runs inside the tag filter.
- **Accounts:** sign up and sign in with e-mail and password.
  - Each user only sees and changes their own notes, collections and tags.

## App option chosen

Continued with the notes app from the mid-sprint project.

## Running locally

1. Create `.env.local` in the project root, using `.env.example` as a template. Fill in the values from your Supabase project's API settings:

   ```env
   NEXT_PUBLIC_SUPABASE_URL=...
   NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=...
   ```

2. Install the dependencies and start the app:

   ```bash
   npm install
   npm run dev
   ```

3. Open [localhost:3000](http://localhost:3000). You'll be sent to the sign-in page, or to your notes at `/workspace` if you're already signed in.

Database changes are migration files in `supabase/migrations/`, applied with the Supabase CLI (`npx supabase db push`).

## Security

- **Server-side route protection** ([#9](https://github.com/regiswilll/notes-lab/pull/9), [#12](https://github.com/regiswilll/notes-lab/pull/12), [#13](https://github.com/regiswilll/notes-lab/pull/13))
  - Every page under `/workspace` checks the user on the server before rendering anything. It uses `requireUser()` (`supabase.auth.getClaims()`, which verifies the session token's signature) and redirects to the sign-in page if there's no user.
  - Every Server Action does the same check first.
  - The landing page `/` decides on the server whether to send you to `/workspace` or to sign-in.
  - The proxy (`proxy.ts`) refreshes the session on each request and redirects signed-out visitors as a first layer, but the app doesn't rely on it alone.
  - There are no client-side checks.
- **Row Level Security on all four tables** ([#10](https://github.com/regiswilll/notes-lab/pull/10))
  - `notes`, `collections`, `tags` and `note_tags` each have a `user_id` column that points to `auth.users`. The database fills it in with `auth.uid()`, so the app never sends it.
  - RLS policies only let a signed-in user select, insert, update and delete their own rows. Signed-out requests get nothing.
  - Foreign keys include `user_id`, so a note can't be linked to another user's collection or tags.
- **No browser storage**
  - No user data is kept in `localStorage` or `sessionStorage`; everything lives in Supabase.
  - The sign-in session is kept in cookies by `@supabase/ssr`.
  - Signing out does a full page load, so no filled-in pages stay in the tab ([#15](https://github.com/regiswilll/notes-lab/pull/15)).
- **Secrets**
  - `.env.local` is listed in `.gitignore` (`.env*.local`) and has never been committed.
  - Only `.env.example`, with no real values, is in the repository.
  - The app only uses Supabase's publishable key, never a secret or service-role key.

## Data ownership evidence

SQL screenshots from the Supabase SQL editor. They show every note with its owner, each user's row counts, and that no note is missing an owner.

![Data ownership evidence — SQL screenshot - ‘Bonus 2](FDA7A134-7FD3-4FFB-8F10-4310964BF212.png)
![data ownership 2](652543AA-C176-4B56-AF7E-7C4E33E77B45.png) 
![data ownership 3](520867C1-0A41-4F77-8509-81E45F3859D2.png)

## Optional tasks

### Minimalist design ([#16](https://github.com/regiswilll/notes-lab/pull/16))

A clean, minimalist look in light and dark mode:
- Neutral greys with one light turquoise accent.
- Subtle borders instead of shadows, and clear focus states.
- A header with the app name on the left, and the user's e-mail and Sign out on the right.

**How to test:**
1. With your system in dark mode, open the sign-in page and `/workspace`. Both are dark, with turquoise buttons and the Notes mark.
2. Switch the system to light mode. Everything turns light.
3. In `/workspace`:
   - The header shows Notes on the left, and your e-mail and Sign out on the right.
   - The open note is marked in the sidebar.
   - Pressing Tab shows a focus ring on each control.
4. Narrow the window to phone width. The sidebar, the open note and the notes list stack vertically.

### Password-reset flow

This uses the password-reset pages that came with the Supabase starter. It has no pull request of its own; the only change was that a successful reset now leads to `/workspace` (part of [#9](https://github.com/regiswilll/notes-lab/pull/9)).

**How to test:**
1. On the sign-in page, click "Forgot your password?".
2. Enter your e-mail and press "Send reset email". The page says to check your e-mail.
3. Open the link in the e-mail, in the same browser. It opens the "Reset Your Password" page.
4. Enter a new password and save. You land on `/workspace`.
5. Sign out, then sign in with the new password.

The reset link must be opened in the browser that asked for it. An expired or already-used link only shows an error when you try to save the new password.

## Project documents

- `CLAUDE.md`: how the code is organised and the rules for working on it.
- `docs/supabase-schema.md`: the database tables, relationships and access rules.
- `REFLECTION.md`: the project reflection.
