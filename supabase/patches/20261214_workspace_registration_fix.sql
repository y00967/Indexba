-- Mstchrk production hotfix (applied to Supabase project vcficgzaqothvluxfugp)
-- Creates private cloud workspace tables and corrects new-account profile creation.
-- Safe to re-run.

CREATE TABLE IF NOT EXISTS public.user_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL DEFAULT '',
  note_date date,
  content text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.user_library_refs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 180),
  url text NOT NULL CHECK (url ~* '^https?://'),
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.user_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_library_refs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users manage own notes" ON public.user_notes;
CREATE POLICY "Users manage own notes" ON public.user_notes
FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users manage own library refs" ON public.user_library_refs;
CREATE POLICY "Users manage own library refs" ON public.user_library_refs
FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_notes TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_library_refs TO authenticated;

CREATE INDEX IF NOT EXISTS user_notes_user_created_idx
ON public.user_notes(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS user_library_refs_user_created_idx
ON public.user_library_refs(user_id, created_at DESC);

-- The existing on_auth_user_created trigger calls this function.
-- Keep one trigger; do not add a duplicate auth.users trigger.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_type text := COALESCE(NEW.raw_user_meta_data ->> 'account_type', 'client');
BEGIN
  IF v_type NOT IN ('client', 'lawyer', 'agent') THEN
    v_type := 'client';
  END IF;

  INSERT INTO public.profiles
    (id, full_name, phone, account_type, status, account_status, email)
  VALUES
    (NEW.id,
     COALESCE(NEW.raw_user_meta_data ->> 'full_name', ''),
     NULLIF(NEW.raw_user_meta_data ->> 'phone', ''),
     v_type,
     'pending',
     'pending',
     NEW.email)
  ON CONFLICT (id) DO UPDATE SET
    full_name = EXCLUDED.full_name,
    phone = EXCLUDED.phone,
    account_type = EXCLUDED.account_type,
    email = EXCLUDED.email;

  IF v_type = 'agent' THEN
    INSERT INTO public.real_estate_agents (user_id, phone_public, approved)
    VALUES (NEW.id, NULLIF(NEW.raw_user_meta_data ->> 'phone', ''), false)
    ON CONFLICT (user_id) DO NOTHING;
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
REVOKE ALL ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;

-- Harden the shared timestamp trigger function against search_path changes.
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
BEGIN
  NEW.updated_at = pg_catalog.now();
  RETURN NEW;
END;
$function$;
