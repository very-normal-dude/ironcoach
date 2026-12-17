"""Seed a new synthetic ANES account on the disposable loopback demo server."""

import argparse
from datetime import date, timedelta
from getpass import getpass
from uuid import uuid4

import httpx

from app.services.intelligence.adaptive_energy import closed_window
from scripts.eval_anes import PROFILE


def seed(client, email, password, today):
    def request(method, path, **kwargs):
        response = client.request(method, path, **kwargs)
        response.raise_for_status()
        return response.json()

    request("POST", "/auth/register", json={"age": 30, "accepted_terms": True, "email": email, "password": password})
    session = request("POST", "/auth/login", data={"username": email, "password": password})
    client.headers["Authorization"] = f"Bearer {session['access_token']}"
    request("PATCH", "/auth/me", json={
        "display_name": "Demo Athlete", "age": 30, "height_cm": 170,
        "weight_kg": 70, "goal": "maintain",
    })
    food = request("POST", "/foods", json={
        "name": "Synthetic demo meal", "calories": 200, "protein_g": 10,
        "carbs_g": 22, "fat_g": 8,
    })
    start, end = closed_window(today)
    for offset in range((today - start).days):
        day = (start + timedelta(days=offset)).isoformat()
        request("POST", "/bodyweights", json={"date": day, "weight_kg": 70})
        request("POST", "/meals", json={"date": day, "food_id": food["id"], "quantity_g": 1080})
        meals = request("GET", "/meals", params={"date": day})
        request("PUT", f"/nutrition/days/{day}/completeness", json={
            "status": "complete", "today": today.isoformat(),
            "meal_revision": meals["meal_revision"],
        })

    preview = request("POST", "/intelligence/nutrition/adaptive-estimate", json={
        **PROFILE, "today": today.isoformat(), "activity_stable": True,
    })
    if preview["rule_code"] != "STABLE_WEIGHT_ESTIMATE":
        raise RuntimeError(f"Unexpected synthetic preview decision: {preview['rule_code']}")
    return start, end


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--disposable", action="store_true", required=True,
                        help="Confirm localhost:8000 is using a disposable database.")
    parser.parse_args()
    password = getpass("Password for the new synthetic account: ")
    if not 8 <= len(password) <= 64 or len(password.encode("utf-8")) > 72:
        parser.error("Use 8 to 64 characters and at most 72 UTF-8 bytes.")
    email = f"demo-anes-{uuid4().hex[:12]}@example.com"
    print(f"Synthetic account email: {email}", flush=True)
    with httpx.Client(base_url="http://127.0.0.1:8000", timeout=15) as client:
        first, last = seed(client, email, password, date.today())
    print(f"Verified STABLE_WEIGHT_ESTIMATE for the closed window {first} through {last}.")


if __name__ == "__main__":
    main()
