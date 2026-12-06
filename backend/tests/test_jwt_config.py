import secrets

import jwt
import pytest
from pydantic import SecretStr, ValidationError

from app.config import Settings, settings
from app.security import create_access_token, decode_access_token


@pytest.mark.parametrize("value", [
    None,
    "",
    " " * 40,
    "short-private-value",
    "dev-only-change-me-use-a-long-random-string-in-env",
    "change-this-to-a-long-random-string",
], ids=["missing", "empty", "spaces", "short", "old-default", "old-example"])
def test_invalid_signing_key(monkeypatch, value):
    monkeypatch.delenv("SECRET_KEY", raising=False)
    if value is not None:
        monkeypatch.setenv("SECRET_KEY", value)
    monkeypatch.setenv("LLM_API_KEY", "private-provider-test-value")
    with pytest.raises(ValidationError) as exc:
        Settings(_env_file=None)
    assert exc.value.errors()[0]["loc"] == ("secret_key",)
    assert "private-provider-test-value" not in str(exc.value)
    if value and value.strip():
        assert value not in str(exc.value)


def test_valid_key_from_file_and_environment(monkeypatch, tmp_path):
    monkeypatch.delenv("SECRET_KEY", raising=False)
    file_key = secrets.token_hex(32)
    env_file = tmp_path / ".env"
    env_file.write_text(f"SECRET_KEY={file_key}\n")
    config = Settings(_env_file=env_file)
    assert config.secret_key.get_secret_value() == file_key
    assert file_key not in repr(config)

    env_key = secrets.token_hex(32)
    monkeypatch.setenv("SECRET_KEY", env_key)
    assert Settings(_env_file=env_file).secret_key.get_secret_value() == env_key


def test_key_rotation_invalidates_old_tokens(monkeypatch):
    token = create_access_token(42)
    assert decode_access_token(token) == 42
    monkeypatch.setattr(settings, "secret_key", SecretStr(secrets.token_hex(32)))
    assert decode_access_token(token) is None
    assert decode_access_token(create_access_token(42)) == 42


def test_signed_token_requires_expiration():
    token = jwt.encode(
        {"sub": "42"},
        settings.secret_key.get_secret_value(),
        algorithm="HS256",
    )
    assert decode_access_token(token) is None
