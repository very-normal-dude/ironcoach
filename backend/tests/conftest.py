"""Initialize the app settings with a temporary private key before test collection."""
import os
import secrets
from unittest.mock import patch

with patch.dict(os.environ, SECRET_KEY=secrets.token_hex(32)):
    from app.config import settings  # noqa: F401
