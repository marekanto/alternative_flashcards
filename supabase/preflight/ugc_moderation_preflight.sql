-- Read-only preflight for supabase/migrations/202612050001_ugc_moderation.sql.
-- Run this first in the Supabase SQL Editor and review the complete output.
-- This script makes no changes and does not read card contents or user emails.

-- 1) Expected table and column names/types used by the current AltCards app.
SELECT
  c.table_name,
  c.column_name,
  c.data_type,
  c.udt_name,
  c.is_nullable,
  c.column_default
FROM information_schema.columns AS c
WHERE c.table_schema = 'public'
  AND c.table_name IN ('shared_decks', 'deck_copies', 'profiles')
ORDER BY c.table_name, c.ordinal_position;

-- 2) Check whether migration-owned moderation objects already exist.
-- The migration fails closed if any are present so unknown prior state cannot
-- leave existing shared decks silently approved.
SELECT
  to_regclass('public.shared_decks') AS shared_decks,
  to_regclass('public.ugc_moderators') AS ugc_moderators,
  to_regclass('public.ugc_user_blocks') AS ugc_user_blocks,
  to_regclass('public.ugc_deck_reports') AS ugc_deck_reports,
  to_regclass('public.ugc_author_suspensions') AS ugc_author_suspensions,
  to_regclass('public.ugc_moderation_actions') AS ugc_moderation_actions;

-- 3) Current RLS enablement (the migration adds restrictive guards and keeps
-- existing policies; review those policies before applying).
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN ('shared_decks', 'deck_copies', 'profiles')
ORDER BY c.relname;

-- 4) Existing policies on the affected tables. Keep a copy of this output
-- with the deployment record so the migration can be rolled back safely.
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN ('shared_decks', 'deck_copies', 'profiles')
ORDER BY tablename, policyname;

-- 5) Foreign keys involving shared_decks and deck_copies.
SELECT
  child_ns.nspname AS child_schema,
  child.relname AS child_table,
  child_col.attname AS child_column,
  parent_ns.nspname AS parent_schema,
  parent.relname AS parent_table,
  parent_col.attname AS parent_column,
  con.conname AS constraint_name,
  pg_get_constraintdef(con.oid) AS definition
FROM pg_constraint AS con
JOIN pg_class AS child ON child.oid = con.conrelid
JOIN pg_namespace AS child_ns ON child_ns.oid = child.relnamespace
JOIN pg_class AS parent ON parent.oid = con.confrelid
JOIN pg_namespace AS parent_ns ON parent_ns.oid = parent.relnamespace
JOIN LATERAL unnest(con.conkey) WITH ORDINALITY AS child_key(attnum, ord) ON true
JOIN LATERAL unnest(con.confkey) WITH ORDINALITY AS parent_key(attnum, ord)
  ON parent_key.ord = child_key.ord
JOIN pg_attribute AS child_col
  ON child_col.attrelid = child.oid AND child_col.attnum = child_key.attnum
JOIN pg_attribute AS parent_col
  ON parent_col.attrelid = parent.oid AND parent_col.attnum = parent_key.attnum
WHERE con.contype = 'f'
  AND child_ns.nspname = 'public'
  AND (child.relname IN ('shared_decks', 'deck_copies')
       OR parent.relname IN ('shared_decks', 'deck_copies'))
ORDER BY child.relname, con.conname;

-- 6) Row counts and ownership NULL counts. The migration stops if ownership
-- NULLs exist and tightens these columns to NOT NULL transactionally.
SELECT
  (SELECT count(*)::bigint FROM public.shared_decks) AS shared_decks_row_count,
  (SELECT count(*)::bigint FROM public.shared_decks WHERE author_id IS NULL) AS shared_decks_null_author_id_count,
  (SELECT count(*)::bigint FROM public.deck_copies) AS deck_copies_row_count,
  (SELECT count(*)::bigint FROM public.deck_copies WHERE user_id IS NULL) AS deck_copies_null_user_id_count,
  (SELECT count(*)::bigint FROM public.deck_copies WHERE deck_id IS NULL) AS deck_copies_null_deck_id_count;
