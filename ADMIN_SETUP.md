# إعداد أول مدير لمنصة مستشارك

لا تنشئ صفحة الموقع مديراً تلقائياً. هذا مقصود لحماية لوحة الإدارة.

## قبل إنشاء المدير

1. افتح Supabase Dashboard → SQL Editor.
2. نفّذ ملف الترحيل الأساسي:
   `supabase/migrations/20261214000100_mstchrk_auth_and_workspace.sql`
3. نفّذ ملف الترحيل الثاني:
   `supabase/migrations/20261214000200_cloud_workspace.sql`
4. تأكد من ظهور نجاح التنفيذ دون أخطاء.

## إنشاء أول مدير

1. أنشئ حساباً عادياً بالبريد المطلوب من صفحة التسجيل في الموقع، ثم أكّد البريد الإلكتروني.
2. افتح Supabase Dashboard → SQL Editor ونفّذ الاستعلام التالي بعد استبدال البريد بعنوان المدير الفعلي:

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

3. سجّل الخروج من الموقع، ثم سجّل الدخول مجدداً بحساب المدير.
4. افتح لوحة «إدارة المنصة».

إذا لم يُدرج الاستعلام أي صف، فتحقق من وجود الحساب في Authentication → Users ومن صحة البريد الإلكتروني.

## تنبيهات أمنية

- لا تضع مفتاح `service_role` في ملفات HTML أو JavaScript.
- مفتاح `sb_publishable_` مخصص للاستخدام في المتصفح، وتعتمد حماية البيانات على RLS.
- لا تمنح أي مستخدم صلاحية مدير من خلال الواجهة العامة.
- حذف مستخدم Auth يجب أن يتم من إجراء خادمي موثوق، وليس من المتصفح.
