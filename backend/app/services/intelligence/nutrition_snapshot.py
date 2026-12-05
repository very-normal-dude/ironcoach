"""Only derived, actionable nutrition results may cross the history boundary."""
from datetime import date, datetime, timedelta, timezone
from hashlib import sha256
import hmac
from typing import Literal
from uuid import uuid4

import jwt
from fastapi import HTTPException, Response
from pydantic import BaseModel

from app.config import settings
from app.services.intelligence.adaptive_energy import AdaptivePreview
from app.services.intelligence.macronutrients import GramRange, MacroPreview
from app.services.intelligence.nutrition_engine import InitialNutritionResult


HEADER = "X-IronCoach-Nutrition-Preview"
AUDIENCE = "ironcoach:nutrition-preview:v1"
PREVIEW_RESPONSES = {200: {"headers": {HEADER: {
    "description": "Optional signed receipt for explicitly saving an eligible preview within 15 minutes.",
    "schema": {"type": "string"},
}}}}


class NutritionSnapshot(BaseModel):
    kind: Literal["initial", "adaptive", "macros"]
    source: Literal["initial", "adaptive"]
    initial_kcal: int
    initial_model_rmse_kcal: int
    adaptive_kcal: int | None = None
    uncertainty: Literal["limited"] = "limited"
    rule_codes: dict[str, str]
    versions: dict[str, str]
    evidence_start: date | None = None
    evidence_end: date | None = None
    balance_start: date | None = None
    balance_end: date | None = None
    ranges: dict[str, GramRange] | None = None


def snapshot_for(result):
    macro = result if isinstance(result, MacroPreview) else None
    if macro is not None and not macro.ranges:
        return None
    adaptive = macro.maintenance if macro else result if isinstance(result, AdaptivePreview) else None
    initial = adaptive.initial if adaptive else result
    if not isinstance(initial, InitialNutritionResult) or initial.estimated_maintenance_kcal_per_day is None:
        return None
    if adaptive and not macro and adaptive.adaptive_maintenance_kcal_per_day is None:
        return None
    codes = {"initial": initial.rule_code}
    versions = {"initial": initial.rule_version}
    if adaptive:
        codes["adaptive"] = adaptive.rule_code
        versions["adaptive"] = adaptive.rule_version
    if macro:
        codes["macros"] = macro.rule_code
        versions["macros"] = macro.rule_version
        codes["balance"] = macro.balance.rule_code
    return NutritionSnapshot(
        kind="macros" if macro else "adaptive" if adaptive else "initial",
        source=macro.source if macro else "adaptive" if adaptive else "initial",
        initial_kcal=initial.estimated_maintenance_kcal_per_day,
        initial_model_rmse_kcal=initial.model_rmse_kcal_per_day,
        adaptive_kcal=adaptive.adaptive_maintenance_kcal_per_day if adaptive else None,
        evidence_start=adaptive.window_start if adaptive else None,
        evidence_end=adaptive.window_end if adaptive else None,
        balance_start=macro.balance.start if macro else None,
        balance_end=macro.balance.end if macro else None,
        ranges=macro.ranges if macro else None, rule_codes=codes, versions=versions)


def signing_key():
    return hmac.digest(settings.secret_key.get_secret_value().encode(), AUDIENCE.encode(), sha256)


def attach_receipt(response: Response, user_id, result):
    snapshot = snapshot_for(result)
    if snapshot is not None:
        now = datetime.now(timezone.utc)
        claims = {"aud": AUDIENCE, "sub": str(user_id), "jti": uuid4().hex,
                  "iat": now, "exp": now + timedelta(minutes=15), "snapshot": snapshot.model_dump(mode="json")}
        response.headers[HEADER] = jwt.encode(claims, signing_key(), algorithm="HS256")
    return result


def read_receipt(token, user_id):
    try:
        claims = jwt.decode(token, signing_key(), algorithms=["HS256"], audience=AUDIENCE,
                            options={"require": ["sub", "jti", "iat", "exp", "snapshot"]})
    except jwt.ExpiredSignatureError:
        raise HTTPException(410, "Preview expired") from None
    except jwt.PyJWTError:
        raise HTTPException(422, "Invalid preview") from None
    if claims["sub"] != str(user_id):
        raise HTTPException(404, "Preview unavailable")
    return claims
