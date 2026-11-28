"""A small daily allowance of AI requests per user, so one person cannot use up a shared free quota.

Kept in memory: it resets when the server restarts. Fine for a student project; a real deployment
would store the counts in the database.
"""
import threading
from collections import defaultdict
from datetime import date

from fastapi import HTTPException

from app.config import settings

_lock = threading.Lock()
_counts: dict[tuple[int, date], int] = defaultdict(int)


def count_request(user_id: int) -> None:
    """Call right before a real AI request. Raises 429 when the user's daily allowance is used."""
    today = date.today()
    with _lock:
        for key in [k for k in _counts if k[1] != today]:
            del _counts[key]
        key = (user_id, today)
        limit = settings.ai_requests_per_user_per_day
        if _counts[key] >= limit:
            raise HTTPException(
                status_code=429,
                detail=f"Daily AI limit reached ({limit} requests). Please try again tomorrow.",
            )
        _counts[key] += 1


def reset() -> None:
    with _lock:
        _counts.clear()
