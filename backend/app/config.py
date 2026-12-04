from typing import Literal

from pydantic import SecretStr

from app.jwt_settings import JWTSettings


class Settings(JWTSettings):
    # SQLite works out of the box. Later, switch to PostgreSQL by changing
    # DATABASE_URL in your .env, e.g. postgresql+psycopg://user:pass@localhost/ironcoach
    database_url: str = "sqlite:///./ironcoach.db"
    access_token_expire_minutes: int = 60 * 24  # 1 day
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_security: Literal["starttls", "ssl", "local"] = "starttls"
    smtp_sender: str = ""
    smtp_username: str = ""
    smtp_password: SecretStr = SecretStr("")
    # --- AI provider (any OpenAI-compatible chat API: Gemini, Groq, OpenRouter, ...) ---
    # The AI features need ALL of: llm_api_key, llm_model, llm_base_url. Without them /advice and /chat
    # answer with clearly marked demo text (is_mock = true) and cost nothing.
    llm_api_key: str = ""
    llm_model: str = ""  # copy a model name from your provider's dashboard (names change often)
    llm_base_url: str = "https://generativelanguage.googleapis.com/v1beta/openai"
    llm_timeout_seconds: float = 30
    # Optional. Some "thinking" models spend their answer space on thinking and return nothing.
    # Set to low (supported by Gemini) to prevent that. Leave empty to send nothing extra.
    llm_reasoning_effort: str = ""
    # Free tiers are small, so each user gets a daily allowance of AI requests (resets when the server restarts).
    ai_requests_per_user_per_day: int = 20
    # Exercise images are hosted publicly by the free-exercise-db project (public domain).
    exercise_image_base_url: str = "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises"


settings = Settings()
