# مستشارك

منصة عربية للخدمات القانونية والعقارية، بواجهة RTL، ومصادقة وتخزين بيانات عبر Supabase.

## الملفات الأساسية

- `index.html`: واجهة المنصة وتكامل Supabase.
- `supabase/migrations/`: ملفات إنشاء الجداول وسياسات الحماية.
- `ADMIN_SETUP.md`: خطوات إعداد أول مدير.

## نشر الواجهة عبر GitHub Pages

1. افتح المستودع ثم **Settings → Pages**.
2. في **Build and deployment** اختر **Deploy from a branch**.
3. اختر الفرع `main` والمجلد `/(root)` ثم **Save**.
4. انتظر اكتمال النشر، ثم افتح رابط GitHub Pages الظاهر في الصفحة.

المنصة صفحة HTML مستقلة؛ لا تحتاج إلى `npm install` أو أمر بناء.

## إعداد Supabase لأول مرة

مشروع Supabase المرتبط بالواجهة:

- Project URL: `https://vcficgzaqothvluxfugp.supabase.co`

نفّذ ملفي SQL بالترتيب التالي، مرة واحدة لكل ملف، من **Supabase Dashboard → SQL Editor**:

1. `supabase/migrations/20261214000100_mstchrk_auth_and_workspace.sql`
2. `supabase/migrations/20261214000200_cloud_workspace.sql`

الملف الأول يجهّز المصادقة والجداول الأساسية وصلاحيات الإدارة. الملف الثاني يجهّز التخزين السحابي للمفكرة والمكتبة وسياسات RLS الخاصة بهما.

بعد تنفيذ الملفين، اتبع `ADMIN_SETUP.md` لإنشاء أول حساب مدير بطريقة آمنة.

## ملاحظات أمنية

- استخدم مفتاح Supabase من نوع `sb_publishable_` في الواجهة فقط.
- لا تضع مفتاح `service_role` في HTML أو JavaScript أو أي ملف عام.
- تعتمد حماية بيانات المستخدمين على سياسات Row Level Security (RLS).
- لا تمنح صلاحية المدير من الواجهة العامة.
- لم يعتبر إعداد Supabase مكتملاً حتى يتم تنفيذ ملفي SQL والتحقق من نجاحهما.
