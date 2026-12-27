# مصدر البراويز ورخصها

| البراويز | المصدر | الرخصة |
|---|---|---|
| 9 للسورة و9 للصفحة (`sura_frame_*` و`page_border_*`) | [quran-ws/quran-assets](https://github.com/quran-ws/quran-assets)، وهي مكتبة البراويز بتاعة quran-engine | زخارف مصاحف مجمع الملك فهد. المكتبة مسجّلة إن المجمع سمح بكل استخدام ما عدا الطباعة جوه السعودية (`licenses/`) |
| `sura_frame_quran_android` | [quran/quran_android](https://github.com/quran/quran_android)، ملف `chapter_hdr.png` | **GPL 3**، وصفحة المشروع طالبة الاستخدام غير الربحي بس |
| `surah_title` (الأصلي) | الـ SDK بتاعتنا | — |

**قبل نشر أبلكيشن مقفول الكود:** امسح برواز quran_android أو خد إذن أصحابه. المسح: السطر `QURAN_ANDROID` في `QuranFrames.kt` وملف `drawable-nodpi/sura_frame_quran_android.webp`.

الصور بيعملها `tools/build_frames.py` في مشروع الأندرويد، واتنسخت هنا في `quran_lib/assets/frames/`. المسح في فلاتر: السطر `quranAndroid` في `quran_frames.dart` والملف `assets/frames/sura_frame_quran_android.webp`.
