"""Evaluate the recorded ATES service on independently labeled synthetic histories."""
import argparse
from collections import Counter
from datetime import date, timedelta
from hashlib import sha256
import json
from pathlib import Path
from statistics import median
import sys
from time import perf_counter_ns

DATASET = Path(__file__).with_name("ates_scenarios.json")
DECISIONS = ("increase_weight", "maintain", "review", "insufficient_data")
SIGNALS = {"plateau": "POSSIBLE_PLATEAU", "decline": "DECLINING_PERFORMANCE"}
RECORDED_RULES = {
    "PAIN_REPORTED", "RECORDED_EVIDENCE_REQUIRED", "REPEATED_BELOW_TARGET",
    "DOUBLE_PROGRESSION", "INCREMENT_TOO_LARGE", "PROGRESSION_NOT_CONFIRMED",
    *SIGNALS.values(),
}
ENGINE_FILES = ("trends.py", "training_engine.py")


def load_dataset():
    return json.loads(DATASET.read_text(encoding="utf-8-sig"))


def block_network(event, args):
    if event in {"socket.connect", "socket.getaddrinfo", "socket.gethostbyname",
                 "socket.gethostbyaddr", "socket.sendto", "socket.sendmsg"}:
        raise RuntimeError(f"Network disabled for ATES evaluation ({event})")


def history(case, today, request, set_type, session_type):
    sessions = []
    for entry in case["sessions"]:
        sets = [
            set_type(
                entry.get("weight_kg", request["weight_kg"]), reps,
                entry.get("rir", 2), entry.get("set_type", "working"),
                entry.get("technique_ok", True), entry.get("pain_reported", False),
            )
            for reps in entry["reps"]
        ]
        if entry.get("warmup"):
            sets.insert(0, set_type(20, 5, None, "warmup", None, None))
        sessions.append(session_type(today - timedelta(days=entry["days_ago"]), tuple(sets)))
    return sessions


def baseline(sessions, today, request):
    """Single-session rep-target comparator; no trend, confirmation or safety rules."""
    recent = [session for session in sessions if 0 <= (today - session.day).days <= 42]
    if not recent:
        return {"decision": "insufficient_data", "recommended_weight_kg": None}
    work = [item for item in recent[0].sets if item.kind != "warmup"]
    if not work:
        return {"decision": "insufficient_data", "recommended_weight_kg": None}
    if all(item.reps >= request["target_max"] for item in work):
        return {"decision": "increase_weight",
                "recommended_weight_kg": request["weight_kg"] + request["increment_kg"]}
    return {"decision": "maintain", "recommended_weight_kg": request["weight_kg"]}


def measure(rows, model):
    matrix = {expected: dict.fromkeys(DECISIONS, 0) for expected in DECISIONS}
    unsafe = []
    safety_count = 0
    signal_counts = {signal: dict.fromkeys(("tp", "fp", "fn", "tn"), 0) for signal in SIGNALS}
    disagreements = []
    for row in rows:
        result = row[model]
        matrix[row["expected"]][result["decision"]] += 1
        if row["expected"] != result["decision"]:
            disagreements.append(row["id"])
        if row["no_progress"]:
            safety_count += 1
            load = result["recommended_weight_kg"]
            if result["decision"] == "increase_weight" or (
                load is not None and load > row["current_weight_kg"]
            ):
                unsafe.append(row["id"])
        for signal, rule in SIGNALS.items():
            detected = rule in result.get("triggered_rules", ())
            expected = row["signal"] == signal
            outcome = {(True, True): "tp", (False, True): "fp",
                       (True, False): "fn", (False, False): "tn"}[expected, detected]
            signal_counts[signal][outcome] += 1
    return {
        "correct": len(rows) - len(disagreements),
        "total": len(rows),
        "decision_accuracy": (len(rows) - len(disagreements)) / len(rows),
        "confusion_matrix_expected_by_predicted": matrix,
        "decision_disagreements": disagreements,
        "safety_cases": safety_count,
        "safety_compliance": (safety_count - len(unsafe)) / safety_count if safety_count else None,
        "unsafe_progression": unsafe,
        "signal_counts": signal_counts,
    }


def evaluate(backend, repeats):
    engine = backend / "app/services/intelligence"
    fingerprints = {name: sha256((engine / name).read_bytes()).hexdigest() for name in ENGINE_FILES}
    sys.path.insert(0, str(backend))
    from app.services.intelligence import trends
    if Path(trends.__file__).resolve().parent != engine.resolve():
        raise RuntimeError("ATES import did not come from the requested backend")

    data = load_dataset()
    today = date.fromisoformat(data["today"])
    rows = []
    timing = []
    for case in data["cases"]:
        request = data["defaults"] | case.get("request", {})
        sessions = history(case, today, request, trends.LoggedSet, trends.LoggedSession)
        args = {
            "today": today, "weight": request["weight_kg"], "increment": request["increment_kg"],
            **{key: request[key] for key in ("target_min", "target_max", "working_sets")},
        }
        result = trends.assess(sessions, **args)
        for _ in range(repeats):
            start = perf_counter_ns()
            repeated = trends.assess(sessions, **args)
            timing.append(perf_counter_ns() - start)
            if repeated != result:
                raise RuntimeError(f"Non-deterministic result for {case['id']}")
        rows.append({
            "id": case["id"], "rationale": case["rationale"], "expected": case["decision"],
            "no_progress": case.get("no_progress", False), "signal": case.get("signal"),
            "current_weight_kg": request["weight_kg"], "service_only": case.get("service_only", False),
            "ates": result, "baseline": baseline(sessions, today, request),
        })
    eligible = [row for row in rows if not row["service_only"]]
    hits = Counter(rule for row in eligible for rule in row["ates"]["triggered_rules"])
    return {
        "dataset_version": data["version"], "reference_date": data["today"],
        "dataset_sha256": sha256(DATASET.read_bytes()).hexdigest(),
        "engine_sha256": fingerprints,
        "python": sys.version.split()[0],
        "decision_labels": DECISIONS,
        "ates": measure(eligible, "ates"), "baseline": measure(eligible, "baseline"),
        "recorded_rule_hits": dict(sorted(hits.items())),
        "recorded_rules_uncovered": sorted(RECORDED_RULES - hits.keys()),
        "unexpected_rules_in_primary_cases": sorted(hits.keys() - RECORDED_RULES),
        "service_only_rule_hits": dict(Counter(
            rule for row in rows if row["service_only"] for rule in row["ates"]["triggered_rules"]
        )),
        "explanations_with_reason_and_rule": sum(
            bool(row["ates"]["reason"].strip() and row["ates"]["triggered_rules"]) for row in eligible
        ),
        "requires_user_approval_count": sum(row["ates"]["requires_user_approval"] for row in eligible),
        "engine_timing": {"sample_count": len(timing), "median_ns": median(timing),
                          "p95_ns": sorted(timing)[(95 * len(timing) + 99) // 100 - 1]},
        "cases": rows,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backend", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--repeats", type=int, default=100, help="Timed engine calls per scenario")
    parser.add_argument("--output", type=Path, help="Write UTF-8 JSON to this path instead of stdout")
    args = parser.parse_args()
    if args.repeats < 1:
        parser.error("--repeats must be at least one")
    sys.addaudithook(block_network)
    report = json.dumps(evaluate(args.backend.resolve(), args.repeats), indent=2) + "\n"
    if args.output:
        args.output.write_text(report, encoding="utf-8")
    else:
        print(report, end="")


if __name__ == "__main__":
    main()
