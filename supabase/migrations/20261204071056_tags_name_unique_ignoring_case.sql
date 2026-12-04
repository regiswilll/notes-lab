-- Tag names: unique per user ignoring upper/lower case, enforced by the
-- database.
--
-- The app already treats "Work" and "work" as the same tag, but until now the
-- database only rejected exact duplicates (tags_user_id_name_key on
-- (user_id, name)). Two saves at the same moment, or any other client, could
-- still create both. The live data had no such pairs when this was written
-- (checked 2026-12-04), so the index builds without merging any tags.

-- 1. The new rule. An expression can't be part of a UNIQUE constraint, so this
--    is a unique index. It starts with user_id, so it also serves the RLS
--    policies' user_id filter, as the old constraint's index did.
create unique index tags_user_id_lower_name_key on public.tags (user_id, lower(name));

comment on index public.tags_user_id_lower_name_key is
  'Tag names are unique per user, ignoring upper/lower case. A clash raises 23505, which lib/db.ts turns into a message.';

-- 2. The old case-sensitive rule is now covered by the new one.
alter table public.tags drop constraint tags_user_id_name_key;
