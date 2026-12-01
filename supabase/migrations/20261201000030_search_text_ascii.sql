-- Thanawia: normalize_search_text() written in ASCII only (1 Dec 2026).
--
-- WHY: migration 29 wrote the Arabic letters of normalize_search_text()
-- literally. On the hosted development project the function arrived with its
-- Arabic letters re-encoded (UTF-8 read as Windows-1252, for example U+064B
-- stored as "U+00D9 U+2039"): the schema comparison of 1 Dec 2026 found this
-- one function different from the file, everything else identical. Arabic
-- duplicate-teacher detection and title removal therefore did not work there.
--
-- WHAT: the same function, the same behaviour, with every non-ASCII character
-- given as a Unicode escape (U&'\XXXX'), so no editor, clipboard or file
-- encoding can change it again. Equivalence with migration 29's definition is
-- tested in supabase/tests/catalog_agreements_test.sql.
--
--   U+064B..U+0652  Arabic short vowels and marks, U+0640 tatweel: removed
--   U+0623 U+0625 U+0622 U+0671 (alef forms) -> U+0627 (alef)
--   U+0629 (ta marbuta) -> U+0647 (ha);  U+0649 (alef maqsura) -> U+064A (ya)
--   leading titles: mr, mrs, ms, miss, dr, prof, mister, and the Arabic
--   U+0623, U+0627, "ustaz" (U+0627 U+0633 U+062A U+0627 U+0630, also with
--   U+0647), "mister" (U+0645 U+0633 U+062A U+0631), "miss" (U+0645 U+0633),
--   "d." (U+062F) and "doctor" (U+062F U+0643 U+062A U+0648 U+0631)
--
-- Non-destructive: replaces one function body. Undo: rerun the definition of
-- migration 29 from a UTF-8 copy of the file.

begin;

create or replace function public.normalize_search_text(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(regexp_replace(
           translate(
             regexp_replace(lower(coalesce(p_text, '')), U&'[\064B-\0652\0640]', '', 'g'),
             U&'\0623\0625\0622\0671\0629\0649', U&'\0627\0627\0627\0627\0647\064A'),
           U&'^(mr|mrs|ms|miss|dr|prof|mister|\0623|\0627|\0627\0633\062A\0627\0630|\0627\0633\062A\0627\0630\0647|\0645\0633\062A\0631|\0645\0633|\062F|\062F\0643\062A\0648\0631)[ ./]+', ''),
         '[\s./,-]+', ' ', 'g'))
$$;

commit;
