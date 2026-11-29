from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class JWTSettings(BaseSettings):
    secret_key: SecretStr

    model_config = SettingsConfigDict(env_file=".env", extra="ignore", hide_input_in_errors=True)

    @field_validator("secret_key")
    @classmethod
    def validate_signing_key(cls, secret: SecretStr) -> SecretStr:
        key = secret.get_secret_value()
        placeholders = {
            "dev-only-change-me-use-a-long-random-string-in-env",
            "change-this-to-a-long-random-string",
        }
        if len(key.strip().encode("utf-8")) < 32 or key.strip().casefold() in placeholders:
            raise ValueError("Generate a random SECRET_KEY as described in backend/README.md")
        return secret
