-- مستشارك: التخزين السحابي للمفكرة والمكتبة القانونية
-- آمن لإعادة التنفيذ؛ جميع السجلات مرتبطة بالمستخدم وسياسات RLS تمنع الوصول المتبادل.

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
CREATE POLICY "Users manage own notes"
ON public.user_notes FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users manage own library refs" ON public.user_library_refs;
CREATE POLICY "Users manage own library refs"
ON public.user_library_refs FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_notes TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_library_refs TO authenticated;

CREATE INDEX IF NOT EXISTS user_notes_user_created_idx
ON public.user_notes (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS user_library_refs_user_created_idx
ON public.user_library_refs (user_id, created_at DESC);
