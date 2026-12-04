# Archived migrations

These 11 migrations ran on the live project between 2026-11-19 and 2026-11-28. They are kept for history only.

They can't build a fresh database. The tables were first made in the dashboard, so these files change tables that no migration creates. `20261128080010_add_user_ownership.sql` also gives existing rows to a hard-coded user ID.

`supabase/migrations/20261204065802_baseline.sql` replaces them. It creates the whole schema as it was on 2026-12-04. The Supabase CLI only reads `supabase/migrations/`, so it ignores this folder.

Don't edit these files or move them back.
