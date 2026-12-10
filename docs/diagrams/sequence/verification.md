# مخططات تسلسل ANES وATES

## ANES · معاينة تقدير سعرات المحافظة على الوزن

المخطط يبدأ عند طلب المستخدم المسجّل معاينة التقدير الأولي. يرسل Flutter بيانات النموذج إلى `POST /intelligence/nutrition/initial-estimate`. يمرّر FastAPI المدخلات وعمر صاحب الحساب إلى ANES. يراجع المحرك الأهلية وكفاية المدخلات، ثم يعيد تقديراً يومياً مع مقياس الخطأ أو يعيد سبب الامتناع. [طلب Flutter](../../../mobile/lib/data/repositories/nutrition_preview_repository.dart#L65) · [مسار FastAPI](../../../backend/app/routers/nutrition_intelligence.py#L25) · [قواعد التقدير](../../../backend/app/services/intelligence/nutrition_engine.py#L58)

فرعا `alt` يعيدان `200 OK`. عند صدور التقدير، يضيف الخادم إيصال معاينة موقّعاً إلى ترويسة الاستجابة، ويمكن استخدامه لاحقاً في طلب حفظ مستقل. عند الامتناع، تعرض الواجهة سبباً مترجماً اعتماداً على `rule_code`. [إيصال المعاينة](../../../backend/app/services/intelligence/nutrition_snapshot.py#L78) · [عرض النتيجة](../../../mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart#L225)

## ATES · طلب توصية التدريب وحفظها

المخطط يبدأ بعد تحميل سجل التوصيات وإرسال نموذج صالح. يرسل Flutter إلى `POST /intelligence/training/{exercise_id}/recommendations` الوزن الحالي والزيادة المقترحة والحدين الأدنى والأعلى للتكرارات وعدد مجموعات العمل. يتحقق الخادم من التمرين ويقرأ حتى ست جلسات للمستخدم في آخر 42 يوماً. يستخدم ATES بيانات المجموعات ويعيد قراراً مع سببه. الأسطر الموجّهة إلى قاعدة البيانات تختصر قراءات SQL المرتبطة بالتمرين وسجل الجلسات. [زر الطلب والحفظ](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L91) · [قراءة الجلسات](../../../backend/app/routers/intelligence.py#L77) · [محرك ATES](../../../backend/app/services/intelligence/trends.py#L23)

يعرض إطار `alt` نتائج المراجعة، وعدم كفاية البيانات، وتثبيت الوزن، واقتراح زيادته. يحفظ الخادم القرار ومدخلاته في جميع الفروع، ثم يرجع `201 Created` وتظهر النتيجة في سجل التوصيات. [حفظ القرار](../../../backend/app/routers/intelligence.py#L130)

## التحقق

راجعت اتجاهات الطلبات والردود وفروع `alt` مقابل مسارات Flutter وFastAPI. نجح 61 اختباراً مركّزاً لمحركات التقدير والتوصية ومساراتها. صدّرت PNG وPDF من SVG نفسه، وفحصت الصورتين وصفحتي PDF بصرياً. طابقت النصوص وإحداثيات الأشكال واتجاهات الأسهم بين SVG وملفات Draw.io.
