"""Deterministic double-progression expert system, version 1."""
from dataclasses import dataclass
from decimal import Decimal
from math import isfinite


@dataclass(frozen=True)
class SessionEvidence:
    weights: tuple[float, ...]
    reps: tuple[int, ...]


def recommend(history: list[SessionEvidence], *, weight: float, increment: float,
              target_min: int, target_max: int, working_sets: int,
              technique_ok: bool, rir_at_least_two: bool, pain: bool) -> dict:
    """History is newest first. Only comparable, explicitly confirmed work sets qualify."""
    def result(decision, rule, reason, next_weight=None):
        return dict(decision=decision, triggered_rules=[rule], reason=reason,
                    current_weight_kg=weight, recommended_weight_kg=next_weight,
                    requires_user_approval=True, source="ironcoach_expert_system",
                    rule_version="1.0")
    if pain:
        return result("review", "PAIN_REPORTED", "Stop the painful exercise and seek appropriate assessment if needed.")
    if not technique_ok:
        return result("review", "TECHNIQUE_UNCONFIRMED", "Review technique before changing load.")
    if len(history) < 2:
        return result("insufficient_data", "TWO_SESSIONS_REQUIRED", "Log two comparable sessions first.")
    if any(len(s.weights) != working_sets or len(s.reps) != working_sets or
           any(not isfinite(w) or abs(w-weight)>1e-6 for w in s.weights) or
           any(not 1 <= r <= 30 for r in s.reps) for s in history[:2]):
        return result("insufficient_data", "NONCOMPARABLE_SESSIONS", "Both sessions must contain the same prescribed working sets and load.")
    if all(all(r >= target_max for r in s.reps) for s in history[:2]) and rir_at_least_two:
        if increment / weight > .05 or weight + increment > 1000:
            return result("maintain", "INCREMENT_TOO_LARGE", "Use a smaller available load increment.", weight)
        return result("increase_weight", "DOUBLE_PROGRESSION", "Both sessions reached the upper target with confirmed effort reserve.", float(Decimal(str(weight))+Decimal(str(increment))))
    if all(all(r < target_min for r in s.reps) for s in history[:2]):
        return result("review", "REPEATED_BELOW_TARGET", "Review recovery and consider a lighter load; no automatic reduction.")
    return result("maintain", "PROGRESSION_NOT_CONFIRMED", "Maintain load until progression criteria are met.", weight)
