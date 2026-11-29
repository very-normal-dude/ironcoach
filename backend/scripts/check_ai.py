"""Tests your AI provider settings with one tiny real request.

Run from the backend/ folder (virtual environment active, .env filled in):
    python scripts/check_ai.py

It uses one request of your free quota. It never prints your API key.
"""
import sys
import time
from pathlib import Path
from urllib.parse import urlparse

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.config import settings  # noqa: E402
from app.services import llm  # noqa: E402

HOW_TO_GET_ONE = [
    "Get a free key, then fill three lines in backend/.env (see .env.example):",
    "  Google Gemini : key at aistudio.google.com",
    "  Groq          : key at console.groq.com/keys",
    "  OpenRouter    : key at openrouter.ai/keys (use a model name that ends in :free)",
    "LLM_MODEL: copy a model name from the provider's own list and make sure it is on the free tier.",
]


def diagnose() -> tuple[bool, list[str]]:
    missing = [
        name
        for name, value in (
            ("LLM_API_KEY", settings.llm_api_key),
            ("LLM_MODEL", settings.llm_model),
            ("LLM_BASE_URL", settings.llm_base_url),
        )
        if not value.strip()
    ]
    if missing:
        return False, ["Not configured yet. Missing in backend/.env: " + ", ".join(missing), *HOW_TO_GET_ONE]

    lines = [f"Provider: {urlparse(settings.llm_base_url.strip()).netloc or settings.llm_base_url}", f"Model:    {settings.llm_model}"]
    key = settings.llm_api_key
    if key != key.strip() or key[:1] in "\"'" or key[-1:] in "\"'":
        lines.append("Note: your key seems to have spaces or quote marks around it. Remove them in .env.")
    if settings.llm_base_url.strip().rstrip("/").endswith("/chat/completions"):
        lines.append("Note: LLM_BASE_URL ends with /chat/completions. That is fine, the app removes it.")

    started = time.perf_counter()
    try:
        reply = llm.complete(
            [
                {"role": "system", "content": "This is a connection test. Reply with one short friendly sentence."},
                {"role": "user", "content": "Say hello to IronCoach."},
            ],
            max_tokens=200,
        )
    except llm.LLMError as error:
        lines.append(f"FAILED: {error.message}")
        if error.status_code == 429:
            lines.append("Wait a minute and run it again. Free tiers allow only a few requests per minute and per day.")
        return False, lines
    seconds = time.perf_counter() - started
    lines += [f"The provider answered in {seconds:.1f} seconds:", f"  {reply[:300]}", "", "Everything works. /advice and /chat will now use this provider."]
    return True, lines


def main() -> None:
    ok, lines = diagnose()
    print("\n".join(lines))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
