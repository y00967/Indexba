# إعداد تسجيل الدخول بحساب Google — مستشارك

هذه الخطوات تُكمل زر Google الموجود في `index.html`. لا تضع Client Secret أو أي مفتاح خاص في GitHub أو داخل ملفات الموقع.

## 1) إنشاء عميل OAuth للويب في Google Cloud

1. افتح Google Cloud Console ثم Google Auth Platform > Clients.
2. أنشئ OAuth Client ID جديداً، واختر **Web application**.
3. في **Authorized JavaScript origins** أضف:
   `https://indexba.vercel.app`
4. في **Authorized redirect URIs** أضف هذا العنوان حرفياً:
   `https://vcficgzaqothvluxfugp.supabase.co/auth/v1/callback`
5. احفظ Client ID وClient Secret في مكان آمن.

إذا كانت شاشة موافقة OAuth في وضع Testing، أضف حسابات Google التي ستختبر بها إلى قائمة Test users. قبل الإطلاق العام، أكمل متطلبات النشر والتحقق التي تطلبها Google.

## 2) تفعيل Google في Supabase

1. افتح مشروع **Mstchrk** في Supabase.
2. انتقل إلى Authentication > Sign In / Providers > Google.
3. فعّل Google، ثم أدخل Client ID وClient Secret اللذين أنشأتهما في Google Cloud.
4. احفظ التغييرات.

## 3) ضبط عناوين العودة في Supabase

من Authentication > URL Configuration:

- اجعل **Site URL** هو: `https://indexba.vercel.app/`
- أضف إلى **Redirect URLs**: `https://indexba.vercel.app/`

الكود الحالي يستدعي `signInWithOAuth({ provider: "google", options: { redirectTo: location.origin + location.pathname } })`، لذلك يجب أن يكون عنوان الصفحة التي يبدأ منها تسجيل الدخول ضمن قائمة Redirect URLs المسموح بها.

## 4) الاختبار

1. افتح `https://indexba.vercel.app/` في نافذة متصفح عادية.
2. افتح نافذة تسجيل الدخول واضغط زر Google.
3. اختر حساب اختبار مسموحاً به.
4. تأكد من العودة إلى مستشارك وبقاء جلسة المستخدم فعالة بعد تحديث الصفحة.

## تطبيق Android

تطبيق TWA الحالي يعرض موقع الويب داخل Chrome Custom Tabs؛ لذلك يبدأ تدفق Google من نسخة الويب. لا تنشئ Android OAuth Client منفصلاً إلا إذا انتقل التطبيق إلى تنفيذ Google Sign-In أصلي. عند استخدام عميل Android أصلي، ستطلب Google بصمة SHA-1 لشهادة التوقيع، وتختلف بصمة الاختبار عن بصمة الإصدار.

## مراجع رسمية

- Supabase: https://supabase.com/docs/guides/auth/social-sign-in/auth-google
- Supabase Redirect URLs: https://supabase.com/docs/guides/auth/redirect-urls
