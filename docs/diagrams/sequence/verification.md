# مخططات تسلسل ANES وATES

## ANES · معاينة تقدير سعرات المحافظة على الوزن

المخطط يبدأ عند طلب المستخدم المسجّل معاينة التقدير الأولي. يرسل Flutter بيانات النموذج إلى `POST /intelligence/nutrition/initial-estimate`. يمرّر FastAPI المدخلات وعمر صاحب الحساب إلى ANES. يراجع المحرك الأهلية وكفاية المدخلات، ثم يعيد تقديراً يومياً مع مقياس الخطأ أو يعيد سبب الامتناع. [طلب Flutter](../../../mobile/lib/data/repositories/nutrition_preview_repository.dart#L65) · [مسار FastAPI](../../../backend/app/routers/nutrition_intelligence.py#L25) · [قواعد التقدير](../../../backend/app/services/intelligence/nutrition_engine.py#L58)

فرعا `alt` يعيدان `200 OK`. عند صدور التقدير، يضيف الخادم إيصال معاينة موقّعاً إلى ترويسة الاستجابة، ويمكن استخدامه لاحقاً في طلب حفظ مستقل. عند الامتناع، تعرض الواجهة سبباً مترجماً اعتماداً على `rule_code`. [إيصال المعاينة](../../../backend/app/services/intelligence/nutrition_snapshot.py#L78) · [عرض النتيجة](../../../mobile/lib/features/nutrition/presentation/nutrition_preview_dialog.dart#L225)

## ATES · طلب توصية التدريب وحفظها

يبدأ المخطط بعد تحميل سجل التوصيات. يرسل Flutter طلباً صالحاً مع رمز المصادقة إلى `POST /intelligence/training/{exercise_id}/recommendations`. يتضمّن الطلب `weight_kg` و`increment_kg` و`target_min` و`target_max` و`working_sets`. [إرسال النموذج](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L91) · [مسار الحفظ](../../../backend/app/routers/intelligence.py#L130)

يبحث الخادم عن التمرين ويتحقق من أهليته. يوضّح إطار `break` رجوع `404` عند غياب التمرين أو `422` عندما يكون التمرين غير مدعوم. بعدها، للتمرين المؤهل، يقرأ الخادم أحدث ست جلسات كحد أقصى لهذا المستخدم والتمرين ضمن آخر 42 يوماً. تختصر رسائل قاعدة البيانات قراءات الجلسات والمجموعات. [التحقق وقراءة السجل](../../../backend/app/routers/intelligence.py#L77)

يعرض إطار `alt` نتائج محرك ATES الأربع. يحفظ الخادم القرار ومدخلاته بعد أيٍّ من هذه النتائج، بما فيها `insufficient_data`، ثم يعيد `201 Created` مع السجل المحفوظ. تضيف الواجهة السجل في بداية القائمة. [قواعد ATES](../../../backend/app/services/intelligence/trends.py#L23) · [حفظ القرار](../../../backend/app/routers/intelligence.py#L130) · [تحديث القائمة](../../../mobile/lib/features/workouts/presentation/ates_recommendations_screen.dart#L102)

## التحقق

في المراجعة الأولى لمخططي ANES وATES نجح 61 اختباراً مركّزاً. في مراجعة مخطط ATES المحدّثة نجحت اختبارات الخلفية الـ257. طابقت تسميات مخطط ATES وإحداثيات طرفي كل سهم بين Draw.io وSVG، وصدّرت PNG وPDF من رسم SVG.
