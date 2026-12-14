-- مستشارك: ربط المصادقة والملفات الشخصية والمفكرة
-- نفّذ هذا الملف مرة واحدة من Supabase SQL Editor بعد مراجعة أسماء الجداول الحالية.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS national_number text,
  ADD COLUMN IF NOT EXISTS license_number text,
  ADD COLUMN IF NOT EXISTS city text,
  ADD COLUMN IF NOT EXISTS address text,
  ADD COLUMN IF NOT EXISTS signature text,
  ADD COLUMN IF NOT EXISTS avatar_url text;

-- السماح للمستخدم بإنشاء وتحديث ملفه فقط؛ صلاحيات المدير الحالية تبقى كما هي.
DROP POLICY IF EXISTS "Users insert own profile" ON public.profiles;
REVOKE INSERT ON TABLE public.profiles FROM anon, authenticated;

DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile"
ON public.profiles FOR UPDATE TO authenticated
USING (id = (SELECT auth.uid()))
WITH CHECK (id = (SELECT auth.uid()));

-- إنشاء ملف شخصي تلقائياً عند إنشاء حساب Auth، مع إنشاء طلب المحامي/الوسيط عند الحاجة.
CREATE OR REPLACE FUNCTION public.handle_new_mstchrk_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_type text := COALESCE(NEW.raw_user_meta_data->>'account_type', 'client');
  v_license text := NULLIF(NEW.raw_user_meta_data->>'license_number', '');
BEGIN
  INSERT INTO public.profiles
    (id, full_name, phone, account_type, status, account_status, email,
     national_number, license_number, city, address, signature)
  VALUES
    (NEW.id,
     COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
     NEW.raw_user_meta_data->>'phone',
     v_type, 'pending', 'pending', NEW.email,
     NEW.raw_user_meta_data->>'national_number', v_license,
     NEW.raw_user_meta_data->>'city', NEW.raw_user_meta_data->>'address',
     NEW.raw_user_meta_data->>'signature')
  ON CONFLICT (id) DO UPDATE SET
    full_name = EXCLUDED.full_name,
    phone = EXCLUDED.phone,
    account_type = EXCLUDED.account_type,
    email = EXCLUDED.email,
    national_number = EXCLUDED.national_number,
    license_number = EXCLUDED.license_number,
    city = EXCLUDED.city,
    address = EXCLUDED.address,
    signature = EXCLUDED.signature;

  IF v_type = 'lawyer' AND v_license IS NOT NULL THEN
    INSERT INTO public.lawyer_applications (user_id, license_number, city, application_status)
    SELECT NEW.id, v_license, NEW.raw_user_meta_data->>'city', 'pending'
    WHERE NOT EXISTS (
      SELECT 1 FROM public.lawyer_applications WHERE user_id = NEW.id
    );
  ELSIF v_type = 'agent' THEN
    INSERT INTO public.real_estate_agents (user_id, city, phone_public, approved)
    SELECT NEW.id, NEW.raw_user_meta_data->>'city', NEW.raw_user_meta_data->>'phone', false
    WHERE NOT EXISTS (
      SELECT 1 FROM public.real_estate_agents WHERE user_id = NEW.id
    );
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created_mstchrk ON auth.users;
CREATE TRIGGER on_auth_user_created_mstchrk
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION public.handle_new_mstchrk_user();

-- مفكرة المستخدم الخاصة.
CREATE TABLE IF NOT EXISTS public.user_notes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL DEFAULT '',
  note_date date,
  content text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.user_notes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users manage own notes" ON public.user_notes;
CREATE POLICY "Users manage own notes"
ON public.user_notes FOR ALL TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

-- الإعجابات على المقالات/المنشورات.
CREATE TABLE IF NOT EXISTS public.post_likes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  article_id uuid NOT NULL REFERENCES public.articles(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(article_id, user_id)
);
ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Authenticated read post likes" ON public.post_likes;
CREATE POLICY "Authenticated read post likes"
ON public.post_likes FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users add own post likes" ON public.post_likes;
CREATE POLICY "Users add own post likes"
ON public.post_likes FOR INSERT TO authenticated
WITH CHECK (user_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS "Users remove own post likes" ON public.post_likes;
CREATE POLICY "Users remove own post likes"
ON public.post_likes FOR DELETE TO authenticated
USING (user_id = (SELECT auth.uid()));

COMMENT ON TABLE public.user_notes IS 'Private notes and appointments for each authenticated user.';
COMMENT ON TABLE public.post_likes IS 'Unique likes on articles and posts.';


-- منع المستخدم العادي من تعديل حقول الحالة والصلاحية ونوع الحساب.
REVOKE UPDATE ON TABLE public.profiles FROM anon, authenticated;
GRANT UPDATE (full_name, phone, city, address, signature, avatar_url, updated_at)
ON TABLE public.profiles TO authenticated;

-- تغييرات حالة الحساب والمنشورات تتم عبر RPC يتحقق من is_admin() داخل قاعدة البيانات.
CREATE OR REPLACE FUNCTION public.admin_set_profile_status(target_user_id uuid, new_status text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'admin privileges required';
  END IF;
  IF new_status NOT IN ('pending', 'approved', 'rejected', 'suspended') THEN
    RAISE EXCEPTION 'invalid account status';
  END IF;

  UPDATE public.profiles
  SET status = new_status, account_status = new_status, updated_at = now()
  WHERE id = target_user_id;

  IF new_status = 'approved' THEN
    UPDATE public.lawyer_applications
    SET application_status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
    WHERE user_id = target_user_id;
    UPDATE public.real_estate_agents SET approved = true WHERE user_id = target_user_id;
  ELSIF new_status IN ('rejected', 'suspended') THEN
    UPDATE public.real_estate_agents SET approved = false WHERE user_id = target_user_id;
  END IF;
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_set_profile_status(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_set_article_status(target_article_id uuid, new_status text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'admin privileges required';
  END IF;
  IF new_status NOT IN ('pending', 'published', 'rejected') THEN
    RAISE EXCEPTION 'invalid article status';
  END IF;
  UPDATE public.articles SET status = new_status, updated_at = now()
  WHERE id = target_article_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_set_article_status(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_delete_article(target_article_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'admin privileges required';
  END IF;
  DELETE FROM public.articles WHERE id = target_article_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.admin_delete_article(uuid) TO authenticated;


-- تخزين صور الحسابات في Storage مع تقييد الرفع بمجلد المستخدم.
INSERT INTO storage.buckets (id, name, public)
VALUES ('mstchrk-avatars', 'mstchrk-avatars', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public read Mstchrk avatars" ON storage.objects;
CREATE POLICY "Public read Mstchrk avatars"
ON storage.objects FOR SELECT
USING (bucket_id = 'mstchrk-avatars');

DROP POLICY IF EXISTS "Users upload own Mstchrk avatar" ON storage.objects;
CREATE POLICY "Users upload own Mstchrk avatar"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'mstchrk-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

DROP POLICY IF EXISTS "Users update own Mstchrk avatar" ON storage.objects;
CREATE POLICY "Users update own Mstchrk avatar"
ON storage.objects FOR UPDATE TO authenticated
USING (
  bucket_id = 'mstchrk-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
)
WITH CHECK (
  bucket_id = 'mstchrk-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

DROP POLICY IF EXISTS "Users delete own Mstchrk avatar" ON storage.objects;
CREATE POLICY "Users delete own Mstchrk avatar"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'mstchrk-avatars'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);


-- صور المنشورات: كل مستخدم يرفع إلى مجلده الخاص، والقراءة عامة للمنشورات المنشورة.
INSERT INTO storage.buckets (id, name, public)
VALUES ('mstchrk-posts', 'mstchrk-posts', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public read Mstchrk post images" ON storage.objects;
CREATE POLICY "Public read Mstchrk post images"
ON storage.objects FOR SELECT
USING (bucket_id = 'mstchrk-posts');

DROP POLICY IF EXISTS "Users upload own Mstchrk post images" ON storage.objects;
CREATE POLICY "Users upload own Mstchrk post images"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'mstchrk-posts'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);

DROP POLICY IF EXISTS "Users delete own Mstchrk post images" ON storage.objects;
CREATE POLICY "Users delete own Mstchrk post images"
ON storage.objects FOR DELETE TO authenticated
USING (
  bucket_id = 'mstchrk-posts'
  AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
);


-- علاقات الأعضاء والحظر: تخزين مركزي مع سياسات RLS.
CREATE TABLE IF NOT EXISTS public.friend_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','rejected','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (sender_id <> recipient_id)
);
CREATE INDEX IF NOT EXISTS friend_requests_sender_idx ON public.friend_requests(sender_id, status);
CREATE INDEX IF NOT EXISTS friend_requests_recipient_idx ON public.friend_requests(recipient_id, status);
ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Participants read friend requests" ON public.friend_requests;
CREATE POLICY "Participants read friend requests"
ON public.friend_requests FOR SELECT TO authenticated
USING (sender_id = (SELECT auth.uid()) OR recipient_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS "Users send own friend requests" ON public.friend_requests;
CREATE POLICY "Users send own friend requests"
ON public.friend_requests FOR INSERT TO authenticated
WITH CHECK (sender_id = (SELECT auth.uid()));

CREATE TABLE IF NOT EXISTS public.friendships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user1_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  user2_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (user1_id < user2_id),
  UNIQUE(user1_id, user2_id)
);
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users read own friendships" ON public.friendships;
CREATE POLICY "Users read own friendships"
ON public.friendships FOR SELECT TO authenticated
USING (user1_id = (SELECT auth.uid()) OR user2_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS "Users remove own friendships" ON public.friendships;
CREATE POLICY "Users remove own friendships"
ON public.friendships FOR DELETE TO authenticated
USING (user1_id = (SELECT auth.uid()) OR user2_id = (SELECT auth.uid()));

CREATE TABLE IF NOT EXISTS public.user_blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (blocker_id <> blocked_id),
  UNIQUE(blocker_id, blocked_id)
);
ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users manage own blocks" ON public.user_blocks;
CREATE POLICY "Users manage own blocks"
ON public.user_blocks FOR ALL TO authenticated
USING (blocker_id = (SELECT auth.uid()))
WITH CHECK (blocker_id = (SELECT auth.uid()));

-- إظهار ملف الطرف الآخر فقط عند وجود علاقة أو طلب صداقة أو حظر بين الحسابين.
DROP POLICY IF EXISTS "Users read related profiles" ON public.profiles;
CREATE POLICY "Users read related profiles"
ON public.profiles FOR SELECT TO authenticated
USING (
  id = (SELECT auth.uid())
  OR EXISTS (
    SELECT 1 FROM public.friendships f
    WHERE (f.user1_id = (SELECT auth.uid()) AND f.user2_id = profiles.id)
       OR (f.user2_id = (SELECT auth.uid()) AND f.user1_id = profiles.id)
  )
  OR EXISTS (
    SELECT 1 FROM public.friend_requests r
    WHERE (r.sender_id = (SELECT auth.uid()) AND r.recipient_id = profiles.id)
       OR (r.recipient_id = (SELECT auth.uid()) AND r.sender_id = profiles.id)
  )
  OR EXISTS (
    SELECT 1 FROM public.user_blocks b
    WHERE (b.blocker_id = (SELECT auth.uid()) AND b.blocked_id = profiles.id)
       OR (b.blocked_id = (SELECT auth.uid()) AND b.blocker_id = profiles.id)
  )
);

CREATE OR REPLACE FUNCTION public.send_friend_request(target_user_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  new_request_id uuid;
BEGIN
  IF auth.uid() IS NULL OR target_user_id = auth.uid() THEN
    RAISE EXCEPTION 'invalid friend request';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND account_status = 'approved')
     OR NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = target_user_id AND account_status = 'approved') THEN
    RAISE EXCEPTION 'both accounts must be approved';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.user_blocks b
    WHERE (b.blocker_id = auth.uid() AND b.blocked_id = target_user_id)
       OR (b.blocker_id = target_user_id AND b.blocked_id = auth.uid())
  ) THEN
    RAISE EXCEPTION 'friend request blocked';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.friendships f
    WHERE (f.user1_id = LEAST(auth.uid(), target_user_id) AND f.user2_id = GREATEST(auth.uid(), target_user_id))
  ) THEN
    RAISE EXCEPTION 'already friends';
  END IF;
  INSERT INTO public.friend_requests(sender_id, recipient_id, status)
  VALUES (auth.uid(), target_user_id, 'pending')
  RETURNING id INTO new_request_id;
  RETURN new_request_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.respond_friend_request(request_id uuid, response text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  r public.friend_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.friend_requests WHERE id = request_id FOR UPDATE;
  IF NOT FOUND OR r.status <> 'pending' THEN
    RAISE EXCEPTION 'request not found or already handled';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND account_status = 'approved') THEN
    RAISE EXCEPTION 'account is not approved';
  END IF;
  IF response IN ('accepted','rejected') AND auth.uid() = r.recipient_id THEN
    UPDATE public.friend_requests SET status = response, updated_at = now() WHERE id = request_id;
    IF response = 'accepted' THEN
      INSERT INTO public.friendships(user1_id, user2_id)
      VALUES (LEAST(r.sender_id, r.recipient_id), GREATEST(r.sender_id, r.recipient_id))
      ON CONFLICT (user1_id, user2_id) DO NOTHING;
    END IF;
  ELSIF response = 'cancelled' AND auth.uid() = r.sender_id THEN
    UPDATE public.friend_requests SET status = 'cancelled', updated_at = now() WHERE id = request_id;
  ELSE
    RAISE EXCEPTION 'not allowed to respond to this request';
  END IF;
END;
$$;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.block_member(target_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL OR target_user_id = auth.uid() THEN
    RAISE EXCEPTION 'invalid block target';
  END IF;
  INSERT INTO public.user_blocks(blocker_id, blocked_id)
  VALUES (auth.uid(), target_user_id)
  ON CONFLICT (blocker_id, blocked_id) DO NOTHING;
  DELETE FROM public.friendships
  WHERE (user1_id = LEAST(auth.uid(), target_user_id) AND user2_id = GREATEST(auth.uid(), target_user_id));
  UPDATE public.friend_requests
  SET status = CASE WHEN sender_id = auth.uid() THEN 'cancelled' ELSE 'rejected' END,
      updated_at = now()
  WHERE status = 'pending'
    AND ((sender_id = auth.uid() AND recipient_id = target_user_id)
      OR (sender_id = target_user_id AND recipient_id = auth.uid()));
END;
$$;
GRANT EXECUTE ON FUNCTION public.block_member(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.unblock_member(target_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  DELETE FROM public.user_blocks
  WHERE blocker_id = auth.uid() AND blocked_id = target_user_id;
END;
$$;
GRANT EXECUTE ON FUNCTION public.unblock_member(uuid) TO authenticated;


-- منح صلاحيات Data API اللازمة، مع بقاء حدود الصفوف محكومة بسياسات RLS أعلاه.
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_notes TO authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.post_likes TO authenticated;
GRANT SELECT, INSERT ON TABLE public.friend_requests TO authenticated;
GRANT SELECT, DELETE ON TABLE public.friendships TO authenticated;
GRANT SELECT ON TABLE public.user_blocks TO authenticated;
