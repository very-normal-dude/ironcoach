"""Weekly coaching. The provider can prioritise eligible actions but cannot write prescriptions."""
import json

from fastapi import HTTPException
from sqlalchemy import select

from app import models, schemas
from app.deps import require_adult
from app.services import ai_limits, llm
from app.services.intelligence.nutrition_snapshot import NutritionSnapshot, read_receipt


def nutrition_for_request(db, user, receipt):
    if not receipt:
        return None
    claims = read_receipt(receipt, user.id)
    if user.age is not None and user.age < 19:
        raise HTTPException(409, "Preview no longer eligible")
    record = models.NutritionRecommendation
    row = db.scalar(select(record).where(record.user_id == user.id, record.receipt_id == claims["jti"]))
    if row is not None and (row.snapshot is None or row.feedback == "rejected"):
        raise HTTPException(410, "Preview unavailable")
    return NutritionSnapshot.model_validate(claims["snapshot"])


# Localised explanations are selected by the engine rule, never by provider prose.
REASONS = {
    "PAIN_REPORTED": ("سُجّل ألم. راجع التمرين قبل أي زيادة.", "Pain was logged. Review the exercise before any increase."),
    "DECLINING_PERFORMANCE": ("انخفضت التكرارات في جلسات متتالية. راجع التعافي والحمل.", "Reps fell across comparable sessions. Review recovery and workload."),
    "POSSIBLE_PLATEAU": ("ثبتت التكرارات في أربع جلسات. راجع خطة التمرين.", "Reps were flat for four sessions. Review the plan."),
    "REPEATED_BELOW_TARGET": ("لم تبلغ الحد الأدنى للتكرارات في الجلستين. راجع الحمل والتعافي.", "Both sessions fell short of your rep range. Review load and recovery."),
    "DOUBLE_PROGRESSION": ("بلغت أعلى نطاق التكرارات مع احتياطي كافٍ في الجلستين.", "Both sessions reached the top of your range with reps in reserve."),
    "PROGRESSION_NOT_CONFIRMED": ("لم تكتمل شروط الزيادة في الجلستين.", "The two sessions did not confirm readiness to progress."),
    "INCREMENT_TOO_LARGE": ("خطوة الزيادة المحددة كبيرة. راجعها في تفاصيل التمرين.", "Your selected increment is too large. Review it in exercise details."),
    "RECORDED_EVIDENCE_REQUIRED": ("نحتاج جلستين متطابقتين بالوزن وعدد مجموعات العمل. سجّل نوع المجموعة والتكنيك والألم والتكرارات المتبقية.", "Log two sessions matching your load and working sets. Record set type, technique, pain and reps in reserve."),
}


def training_line(item, ar):
    decision = item["decision"]
    rule = item["triggered_rules"][0]
    reason = REASONS.get(rule, ("راجع سجلات التمرين.", item["reason"]))[not ar]
    weight = item["recommended_weight_kg"]
    label = ""
    if decision == "increase_weight":
        label = f"زيادة مقترحة إلى {weight:g} كغ بعد موافقتك. " if ar else f"Proposed increase to {weight:g} kg, subject to your approval. "
    elif decision == "maintain":
        label = f"ثبّت الوزن عند {weight:g} كغ. " if ar else f"Keep {weight:g} kg. "
    return f"{item['exercise']} — {label}{reason}"


def nutrition_line(result, ar):
    if result is None:
        return ("لإضافة التغذية، أكمل إعداد التغذية التلقائي من الإعدادات وأكّد بيانات النشاط والأهلية."
                if ar else "To include nutrition, complete automatic nutrition setup in Settings and confirm activity and eligibility.")
    adaptive = result.source == "adaptive"
    kcal = result.adaptive_kcal if adaptive else result.initial_kcal
    if ar:
        source = "من سجلاتك" if adaptive else "أوّلي"
        text = f"تقدير {source} لسعرات الحفاظ على الوزن يقارب {kcal} سعرة يومياً."
    else:
        source = "Log-based" if adaptive else "Initial"
        text = f"{source} maintenance estimate of about {kcal} kcal per day."
    if result.ranges:
        labels = {"protein_g": ("بروتين", "protein"), "carbs_g": ("كربوهيدرات", "carbs"), "fat_g": ("دهون", "fat")}
        unit = "غ" if ar else "g"
        text += "\n" + " · ".join(
            f"{labels[key][not ar]} {v.low:g}–{v.high:g} {unit}" for key, v in result.ranges.items()
        )
    return text


def actions(training, nutrition, ar):
    """Only options supported by this user's evidence are offered to the planner."""
    choices = {}
    if any(item["decision"] == "review" for item in training):
        choices["review"] = ("ابدأ بمراجعة التمارين المعلّمة قبل أي تغيير في الحمل.",
                             "Review the flagged exercises before changing their loads.")
    if not training:
        choices["targets"] = ("افتح تفاصيل تمرين قوة وحدّد الوزن وخطوة الزيادة ونطاق التكرارات ومجموعات العمل في ATES.",
                              "Open a strength exercise and set its load, increment, rep range and working sets in ATES.")
    if not training or any(item["decision"] == "insufficient_data" for item in training):
        choices["log"] = ("في الجلسة القادمة، ميّز مجموعات الإحماء وسجّل تقييم كل مجموعة عمل.",
                          "Next session, mark warm-ups separately and record feedback on each working set.")
    if any(item["decision"] in ("maintain", "increase_weight") for item in training):
        choices["compare"] = ("بعد التمرين، قارن التكرارات واحتياطي الجهد بنتيجة الجلسة السابقة.",
                              "After training, compare reps and effort reserve with your last session.")
    if nutrition:
        choices["pair"] = ("راجع سجل الوجبات مع أداء التمرين في نهاية الأسبوع. استخدم تقدير الحفاظ كمرجع تقريبي.",
                           "Review your meal log alongside training performance at week’s end. Treat maintenance as an estimate.")
        if nutrition.source == "initial":
            choices["evidence"] = ("سجّل قياسات الوزن وأكّد أيام الوجبات المكتملة لتحسين التقدير من سجلاتك.",
                                   "Record weigh-ins and confirm complete meal days for a log-based estimate.")
        if nutrition.ranges:
            choices["ranges"] = ("قارن أيام الوجبات المكتملة بنطاقات المغذيات بدل الاعتماد على وجبة واحدة.",
                                 "Compare complete days with the nutrient ranges instead of judging a single meal.")
    return {key: pair[not ar] for key, pair in choices.items()}


def prioritise(options, training, nutrition, summary, user):
    # No names, IDs, meal logs, screening answers or signed receipts cross this boundary.
    if not llm.is_configured():
        return [], "offline"
    require_adult(user)
    context = {
        "sessions": summary["workouts_completed"], "sets": summary["total_sets"],
        "ates": [{key: item[key] for key in ("decision", "current_weight_kg", "recommended_weight_kg")}
                 for item in training],
        "available_actions": options,
    }
    if nutrition:
        context["anes"] = nutrition.model_dump(mode="json", include={"source", "initial_kcal", "adaptive_kcal", "ranges", "uncertainty"})
    messages = [
        {"role": "system", "content": (
            "Plan this week's coaching priorities from ATES and optional ANES. "
            "Order the most useful available actions, prioritising review and missing evidence. "
            "Connect training to nutrition if available. Return ONLY a JSON array of action keys, "
            "without explanations, numbers, or new actions."
        )},
        {"role": "user", "content": json.dumps(context, ensure_ascii=False)},
    ]
    try:
        ai_limits.count_request(user.id)
        raw = llm.complete(messages, max_tokens=300, retry_unavailable=True)
        keys = json.loads(raw.strip().removeprefix("```json").removesuffix("```"))
        if isinstance(keys, list) and keys and all(isinstance(k, str) and k in options for k in keys):
            return keys, "ai"
    except HTTPException as error:
        if error.status_code != 429:
            raise
    except (llm.LLMError, ValueError):
        pass
    return [], "rules"


def compose(user, summary, training, nutrition, lang):
    ar = lang == "ar"
    choices = actions(training, nutrition, ar)
    selected, mode = prioritise(choices, training, nutrition, summary, user)
    required = [k for k in ("review", "targets") if k in choices]
    if nutrition:
        required.append("pair")
    order = list(dict.fromkeys(required + selected + list(choices)))[:4]
    plan = "\n".join("• " + choices[key] for key in order)
    lines = [training_line(item, ar) for item in training]
    if not lines:
        lines.append("لا توجد إعدادات تمرين متاحة لحساب التقدّم." if ar else "No available exercise targets for progression.")
    sections = [
        ("التدريب · ATES" if ar else "Training · ATES") + "\n" + "\n\n".join(lines),
        ("التغذية · ANES" if ar else "Nutrition · ANES") + "\n" + nutrition_line(nutrition, ar),
        ("خطوات الأسبوع" if ar else "This week") + "\n" + plan,
    ]
    summary["expert_plan"] = {
        "ates": training, "anes": nutrition.model_dump(mode="json") if nutrition else None,
        "mode": mode, "priorities": order,
    }
    return schemas.AdviceOut(summary=summary, advice="\n\n".join(sections), is_mock=mode == "offline")

