# إعداد أول مدير لمنصة مستشارك

لا تنشئ صفحة الموقع مديراً تلقائياً. هذا مقصود لحماية لوحة الإدارة.

## الخطوات

1. نفّذ ملف الترحيل:
   `supabase/migrations/20261214000100_mstchrk_auth_and_workspace.sql`
   من Supabase Dashboard → SQL Editor.
2. أنشئ حساباً عادياً ببريد المدير المطلوب من صفحة التسجيل في الموقع، ثم أكّد البريد الإلكتروني.
3. افتح Supabase Dashboard → SQL Editor ونفّذ الاستعلام التالي بعد استبدال البريد:

```sql
insert into public.admin_users (user_id)
select u.id
from auth.users u
where lower(u.email) = lower('PUT_ADMIN_EMAIL_HERE')
  and not exists (
    select 1
    from public.admin_users a
    where a.user_id = u.id
  );
```

4. سجّل الخروج من الموقع، ثم افتح «إدارة المنصة» وسجّل الدخول بالبريد وكلمة المرور نفسيهما.
5. إذا لم يُدرج الاستعلام أي صف، فتحقق من أن الحساب موجود في Authentication → Users وأن البريد مكتوب بصورة صحيحة.

## تنبيهات أمنية

- لا تضع مفتاح `service_role` في ملفات HTML أو JavaScript.
- مفتاح `sb_publishable_` مخصص للاستخدام في المتصفح، وتعتمد حماية البيانات على RLS.
- لا تمنح أي مستخدم صلاحية مدير من خلال الواجهة العامة.
- حذف مستخدم Auth يجب أن يتم من إجراء خادمي موثوق، وليس من المتصفح.
