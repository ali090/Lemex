# كتابة مصدر JS لـ Lemex

مصدر = ملف `.js` واحد يسجّل نفسه بـ `Lemex.source({...})`. ابدأ من `sources/template.js`
وجرّب الشكل الكامل بـ `sources/demo-gallery.js` و`sources/demo-video.js`.

## الدوال المطلوبة
| الدالة | ترجع |
|---|---|
| `sections: [{id,label}]` | أقسام الصفحة الرئيسية للمصدر |
| `section(id, page)` | `{ items: [Item], hasMore: bool }` |
| `search(query, page)` | نفس الشكل |
| `detail(id)` | `{ id, title, cover, description, tags[], type, chapters:[{id,title}] }` |
| `media(id, chapterId)` | صور أو فيديو (أدناه) |

**Item** = `{ id, title, cover, subtitle?, headers? }` — `id` أي نص تحتاجه لاحقاً (غالباً الرابط).
`type` أحد: `video` · `comic` · `gallery`. رتّب `chapters` من الأقدم للأحدث.

**media**
```js
{ kind: 'images', images: [{url}], headers: {} }
{ kind: 'video', streams: [{url, label, headers?}], subtitles: [{url, lang}], headers: {} }
```
`headers` (مثل `Referer`) تُرسل مع تحميل الصور/الفيديو.

## الأدوات المتاحة داخل الملف (`Lemex.*`)
- `await Lemex.http.get(url, {headers})` → `{status, text, url, headers}`
- `await Lemex.http.post(url, body, {headers, contentType})`
- `await Lemex.http.text(url, opt)` / `await Lemex.http.json(url, opt)`
- `Lemex.html.select(html, cssSelector)` → مصفوفة `{tag, text, html, outer, attrs}`
  (للبحث داخل عنصر استخدم `el.html` وليس `el.outer`)
- `Lemex.html.first(html, css)` → أول عنصر أو `null`
- `Lemex.url.resolve(base, relative)` ، `Lemex.log(...)` (يظهر في logcat بوسم `LemexJS`)

لا يوجد `window` ولا `document` ولا `fetch`. الصفحات المحمية بتحدٍّ (Cloudflare) لن تعمل.

## النشر
ضع الملف في مستودع GitHub (فرع `builds`) مع `sources.json`:
```json
{ "name": "My repo",
  "sources": [
    { "id": "mysite", "name": "My Site", "version": 1, "type": "comic",
      "lang": "ar", "adult": true, "url": "mysite.js", "icon": "mysite.png" }
  ] }
```
ثم أضف رابط الـ raw للملف من الإضافات ← المستودعات. ارفع `version` عند كل تعديل ليظهر «تحديث».
