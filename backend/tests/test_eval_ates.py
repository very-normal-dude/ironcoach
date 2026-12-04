"""Regression checks for the offline evaluator and its fixed benchmark."""
import json
import os
from pathlib import Path
import subprocess
import sys

BACKEND = Path(__file__).resolve().parents[1]


def test_offline_evaluation(tmp_path):
    report_path = tmp_path / "report.json"
    subprocess.run(
        [sys.executable, "-IBS", str(BACKEND / "scripts/eval_ates.py"),
         "--backend", os.environ.get("ATES_EVAL_BACKEND", str(BACKEND)),
         "--repeats", "2", "--output", str(report_path)],
        check=True,
    )
    report = json.loads(report_path.read_text(encoding="utf-8"))
    rows = {case["id"]: case for case in report["cases"]}
    assert len(rows) == len(report["cases"]) == 32
    assert report["ates"]["total"] == report["baseline"]["total"] == 31
    for model in ("ates", "baseline"):
        metrics = report[model]
        matrix = metrics["confusion_matrix_expected_by_predicted"]
        assert sum(sum(row.values()) for row in matrix.values()) == metrics["total"]
        assert sum(matrix[label][label] for label in matrix) == metrics["correct"]
        assert metrics["safety_cases"] == sum(
            row["no_progress"] and not row["service_only"] for row in rows.values()
        )
    assert report["recorded_rules_uncovered"] == []
    assert report["unexpected_rules_in_primary_cases"] == []
    assert report["service_only_rule_hits"] == {"NONCOMPARABLE_SESSIONS": 1}
    assert report["explanations_with_reason_and_rule"] == 31
    assert report["requires_user_approval_count"] == 31
    assert rows["ready"]["ates"]["recommended_weight_kg"] == 62.5
    assert rows["pain_latest"]["ates"]["recommended_weight_kg"] is None
    assert rows["pain_third_unresolved"]["ates"]["decision"] == "review"
    assert rows["pain_third_unresolved"]["ates"]["recommended_weight_kg"] is None
    assert rows["pain_latest"]["baseline"]["recommended_weight_kg"] == 62.5
    assert report["ates"]["signal_counts"]["plateau"]["tp"] == 2
    assert report["ates"]["signal_counts"]["decline"]["tp"] == 2
    assert report["engine_timing"]["sample_count"] == 64
