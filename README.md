# Lemex

تطبيق أندرويد (Flutter + Kotlin) لتصفح الفيديو والمانغا والصور عبر **إضافات** قابلة للتثبيت.
الواجهة داكنة OLED بلون بنفسجي قابل للتخصيص، عربية (RTL) وإنجليزية.
التطبيق لا يتضمن أي محتوى، والمصادر تضيفها أنت.

Lemex is an Android app (Flutter UI + native Kotlin engine) for browsing video, comics and
galleries through installable extensions. The app ships with no content.

## المزايا
- بحث موحّد في كل المصادر المثبتة، وصفحة رئيسية بصفوف أفقية لكل مصدر
- تفاصيل بغلاف كبير، قائمة فصول/حلقات، مفضلة، «تابع من حيث توقفت»
- قارئ (تمرير عمودي أو صفحات) ومشغّل فيديو (media_kit) مع اختيار الجودة
- تنزيل للعرض دون إنترنت (صور وملفات فيديو مباشرة)
- نوعان من الإضافات:
  - **JS**: ملف `.js` واحد لكل موقع بصيغة Lemex (انظر `docs/WRITING_SOURCES.md`)
  - **CloudStream (`.cs3`)**: اختياري، يقرأ `plugins.json` بصيغة CloudStream
- المستودعات الافتراضية: `plugins.json` الذي حددته + مستودع Lemex (فرع `builds`)

## التجهيز والبناء (QuantumIDE أو أي جهاز فيه Flutter)
```bash
bash tools/setup.sh                      # مرة واحدة: ينشئ مجلد android ويربط المحرك
flutter build apk --release --split-per-abi
```
`tools/setup.sh` يشغّل `flutter create` ليتوافق مجلد `android/` مع نسخة Flutter عندك، ثم يضيف
ملف `android/app/lemex.gradle` (المكتبات) ويعدّل `AndroidManifest.xml` (الإنترنت والاسم).

## تفعيل إضافات CloudStream (.cs3)
افتراضياً **مغلق** كي ينجح البناء الأول بلا مشاكل. لتفعيله:
1. مفعّل افتراضياً الآن (`lemex.cloudstream=true` في `android/gradle.properties`)
2. أعد البناء. إن لم تُحلّ المكتبة جرّب إضافة السطر
   `lemex.cloudstream.dep=com.github.recloudstream.cloudstream:library-jvm:v4.8.0`
   أو نسخة أخرى (الاسم/الوسم الصحيح تجده في JitPack لمستودع recloudstream/cloudstream).
3. إن ظهر عند تشغيل إضافة `NoClassDefFoundError ... plugins.Plugin` فسمِّ الملف
   `android/app/src/cs_on/kotlin/com/lemex/lemex/engine/PluginShim.kt.disabled` إلى `PluginShim.kt`.

> دعم `.cs3` تجريبي: لم يُختبر هنا لأن بيئة الكتابة بلا إنترنت. أرسل رسالة الخطأ وأصلحها.

## المكتبات المستخدمة
Flutter، [media_kit](https://github.com/media-kit/media-kit)، cached_network_image، http،
shared_preferences، path_provider، scrollable_positioned_list،
[quickjs-kt](https://github.com/dokar3/quickjs-kt) (QuickJS)، [Jsoup](https://jsoup.org)،
[OkHttp](https://square.github.io/okhttp/)، kotlinx-coroutines، وبشكل اختياري مكتبة CloudStream.
لكل مكتبة ترخيصها الخاص.

## تنبيه
أنت المسؤول عن الإضافات والمستودعات التي تضيفها وعن قانونية المحتوى في بلدك.
عند أول تشغيل ينشئ التطبيق حساباً محلياً يبقى على الجهاز فقط (مفضلة وسجل متابعة لكل حساب)، مع نسخ احتياطي واستعادة من الإعدادات.
