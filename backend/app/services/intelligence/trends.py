"""Conservative, deterministic progression using recorded set metadata."""
from dataclasses import dataclass
from datetime import date
from app.services.intelligence.training_engine import SessionEvidence, recommend

RECORDED_RULE_VERSION = '1.1.1'

@dataclass(frozen=True)
class LoggedSet:
    weight: float
    reps: int
    rir: int | None
    kind: str | None
    technique: bool | None
    pain: bool | None

@dataclass(frozen=True)
class LoggedSession:
    day: date
    sets: tuple[LoggedSet, ...]


def assess(sessions, *, today, weight, increment, target_min, target_max, working_sets):
    def result(decision, rule, reason, load=None):
        return dict(decision=decision, triggered_rules=[rule], reason=reason,
                    current_weight_kg=weight, recommended_weight_kg=load,
                    requires_user_approval=True, source='ironcoach_expert_system', rule_version=RECORDED_RULE_VERSION)
    recent = [s for s in sessions if 0 <= (today-s.day).days <= 42][:6]
    if any(x.pain is True for s in recent for x in s.sets):
        return result('review','PAIN_REPORTED','Pain was recorded within the recent assessment history. Review it before increasing the load.')
    comparable = []
    seen = set()
    for s in recent:
        work = [x for x in s.sets if x.kind == 'working']
        if (s.day in seen or any(x.kind not in ('working','warmup') for x in s.sets)
            or len(work) != working_sets or any(abs(x.weight-weight)>1e-6 or x.technique is not True or x.pain is not False or x.rir is None for x in work)):
            break
        seen.add(s.day)
        comparable.append(work)
    if len(comparable)<2:
        return result('insufficient_data','RECORDED_EVIDENCE_REQUIRED','Log two comparable sessions with complete working-set feedback.')
    evidence = [SessionEvidence(tuple(x.weight for x in s),tuple(x.reps for x in s)) for s in comparable]
    base = recommend(evidence, weight=weight, increment=increment,target_min=target_min,target_max=target_max,working_sets=working_sets,technique_ok=True,rir_at_least_two=all(x.rir>=2 for s in comparable[:2] for x in s),pain=False)
    base['rule_version'] = RECORDED_RULE_VERSION
    if base['decision'] != 'maintain':
        return base
    totals = [sum(x.reps for x in s) for s in comparable]
    if len(totals)>=3 and totals[0]<totals[1]<totals[2] and totals[0]<=.9*totals[2]:
        return result('review','DECLINING_PERFORMANCE','Recent comparable performance declined; review recovery and workload.')
    if len(totals)>=4 and len(set(totals[:4]))==1 and (recent[0].day-recent[3].day).days>=14 and all(x.reps<target_max for s in comparable[:4] for x in s):
        return result('review','POSSIBLE_PLATEAU','Four comparable sessions over at least two weeks show no repetition progress.')
    return base
