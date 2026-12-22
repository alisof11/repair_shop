# ملف السياق المرجعي — تطبيق عالم الصيانة (repair_shop)

> **تعليمات للمساعد الذكي في المحادثات الجديدة:**  
> اقرأ هذا الملف لاستعادة كامل سياق مشروع **عالم الصيانة** (`repair_shop`)، بما في ذلك البنية البرمجية، التعديلات المنجزة، حلول مشاكل البناء على ويندوز، والخطوات القادمة المخطط لها.

---

## 1. معلومات المشروع الأساسية
- **اسم التطبيق:** عالم الصيانة (`repair_shop`)
- **مسار المشروع المحلي:** `D:\repair_shop`
- **الإطار البرمجي:** Flutter (Android)
- **مستودع GitHub (خاص - Private):** `https://github.com/alisof11/repair_shop.git`
- **إعدادات Git:**
  - `user.name`: `alisof11`
  - `user.email`: `ali1r1.gis@gmail.com`
- **جهاز الاختبار:** `SM N986B` (يتم التثبيت السريع عبر `flutter install`).

---

## 2. العملات والمنطق المالي المعتمد
- **العملات المدعومة فقط:** الدولار الأمريكي (**USD**) والليرة السورية (**SYP**).
- **إزالة الليرة التركية (`TRY` / `try_rate`):** تم حذفها بالكامل من قاعدة البيانات والواجهات والإعدادات (`database_helper.dart`، `dashboard_tab.dart`، `repair_details_sheet.dart`، `settings_tab.dart`).
- **منطق الربح في الصيانة:**
  - قبل التسليم: يُعرض كـ **«الربح المتوقع (يُحسب عند التسليم)»**.
  - عند التسليم (`تم التسليم`): يُحتسب كـ **صافي ربح فعلي** (`السعر - التكلفة`).
  - للأجهزة المرفوضة (`مرفوض`): الربح يساوي `0`.

---

## 3. أبرز الملفات والوظائف في التطبيق
- **`lib/database_helper.dart`:** إدارة قاعدة بيانات SQLite المحلية، النسخ الاحتياطي، سحب قطع الغيار من المستودع (`consumeProductForRepair`)، سجل حركات الجهاز (`repair_logs`)، وإعادة ضبط المصنع (`factoryResetDatabase`).
- **`lib/screens/dashboard_tab.dart`:** لوحة التحكم الرئيسية، الإحصائيات المالية، والديون.
- **`lib/widgets/repair_details_sheet.dart`:** نافذة تفاصيل وتعديل سند الصيانة، سحب قطعة غيار من المستودع وإضافتها للتكلفة، نسخ رسالة واتساب جاهزة للزبون، طباعة/مشاركة سند PDF (`pdf_helper.dart`)، وعرض سجل حركات الجهاز.
- **`lib/screens/settings_tab.dart`:**
  - النسخ الاحتياطي السحابي التلقائي عبر **Google Drive** (`google_drive_service.dart`).
  - النسخ الاحتياطي المحلي ومشاركة/استعادة ملف `.db`.
  - بيانات الورشة والفواتير.
  - سعر صرف الدولار مقابل الليرة السورية (`syp_rate`)، العملة الافتراضية (`USD` أو `SYP`)، وخيار إظهار التحويل.
  - تنبيهات الأجهزة المتأخرة على الرف (قيد الصيانة / جاهز للتسليم).
  - قفل التطبيق بالبصمة/قفل الهاتف أو رمز PIN (`local_auth`).
  - إعادة ضبط المصنع المحمية بالبصمة.
- **تبويبات وشاشات أخرى:** `devices_tab.dart`، `accounts_tab.dart`، `debts_tab.dart`، `sales_tab.dart`، `suppliers_warehouse_tab.dart`، `warehouse_inventory_screen.dart`، `repair_solutions_tab.dart`، `daily_summary_screen.dart`.

---

## 4. إعدادات البناء وحلول مشاكل ويندوز (مهم جداً)
تم حل مشاكل انهيار **Gradle** و **Kotlin Daemon** على نظام Windows عبر ضبط ملف **`android/gradle.properties`** كالتالي:

```properties
org.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError
android.useAndroidX=true
android.enableJetifier=true
kotlin.daemon.enabled=false
kotlin.incremental=false
```

- **أمر بناء النسخة النهائية (Release APK):**
  ```powershell
  flutter build apk --release
  ```
- **مسار ملف الـ APK الناتج:** `D:\repair_shop\build\app\outputs\flutter-apk\app-release.apk` (الحجم التقريبي `76.1 MB`).
- **ملاحظة حول `flutter run`:** في حال حدوث `CRASH` في حزمة `objective_c` أثناء وضع Debug، يُصلح الكاش عبر `dart pub cache repair`، أو يُثبّت الـ Release مباشرة عبر `flutter install`.

---

## 5. أوامر Git المعتمدة لرفع التعديلات
```powershell
git add .
git commit -m "وصف التعديل"
git push
```

---

## 6. الخطوات القادمة المخطط لها
1. **إنشاء مفتاح التوقيع الدائم (`key.jks`):**
   - ربطه بالمشروع (مع استثنائه في `.gitignore` لحمايته).
   - استخراج بصمة `SHA-1` لتفعيل تسجيل الدخول والنسخ الاحتياطي على **Google Drive** بشكل رسمي.
2. **إضافة ميزة التحديث المباشر من داخل التطبيق (In-App Update):**
   - التحديث فوق النسخة المثبتة دون حذفها ودون فقدان قاعدة البيانات (عبر نفس مفتاح التوقيع ورفع رقم `version` في `pubspec.yaml`).
   - استخدام مستودع GitHub عام (Public) مخصص لملفات `APK` وملف `version.json` فقط (دون كشف الكود المصدري).