-- Give the API roles only the table permissions that the app uses.
--
-- Before this migration, anon and authenticated had 8 permissions on the
-- four user tables: SELECT, INSERT, UPDATE, DELETE, and also TRUNCATE,
-- TRIGGER, REFERENCES and MAINTAIN. The last four came from the default
-- privileges of role postgres in schema public. TRUNCATE ignores RLS, so a
-- role that can run it can empty a table for all users.
--
-- After this migration:
--   - authenticated has SELECT, INSERT, UPDATE and DELETE. RLS then limits
--     each user to their own rows.
--   - anon has no table permissions. The app never reads or writes tables
--     for signed-out visitors, and no policy is for anon.
--   - New tables that postgres makes in public do not get TRUNCATE, TRIGGER,
--     REFERENCES or MAINTAIN for anon and authenticated. Each new table
--     must grant what it needs in its own migration.

revoke truncate, trigger, references, maintain
  on public.notes, public.collections, public.tags, public.note_tags
  from anon, authenticated;

revoke all
  on public.notes, public.collections, public.tags, public.note_tags
  from anon;

alter default privileges for role postgres in schema public
  revoke truncate, trigger, references, maintain on tables
  from anon, authenticated;
