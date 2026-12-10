"""Initialize isolated app settings before test collection."""
import os
import secrets
from unittest.mock import patch

with patch.dict(
    os.environ,
    SECRET_KEY=secrets.token_hex(32),
    LLM_API_KEY="",
    LLM_MODEL="",
    LLM_BASE_URL="https://ai.example.test/v1",
):
    from app.config import settings  # noqa: F401
