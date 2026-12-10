"""Talks to an AI provider that offers an OpenAI-compatible chat API (Gemini, Groq, OpenRouter, ...).

Switching provider = changing LLM_BASE_URL, LLM_MODEL and LLM_API_KEY in .env. No code changes.
Error messages raised here are written to be shown to the app user: they never contain the API key.
"""
import logging
from random import uniform
from time import monotonic, sleep

import httpx

from app.config import settings

logger = logging.getLogger("ironcoach.llm")

# Tests replace this with httpx.MockTransport so no real network call is ever made.
_transport: httpx.BaseTransport | None = None


class LLMError(Exception):
    def __init__(self, message: str, status_code: int = 502):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def is_configured() -> bool:
    return bool(settings.llm_api_key and settings.llm_model and settings.llm_base_url)


def complete(
    messages: list[dict],
    temperature: float = 0.4,
    max_tokens: int = 700,
    *,
    retry_unavailable: bool = False,
) -> str:
    """Sends the chat messages and returns the model's text answer."""
    if not is_configured():
        raise LLMError("The AI provider is not configured.", 503)

    base = settings.llm_base_url.strip().rstrip("/")
    if base.endswith("/chat/completions"):  # a common copy-paste mistake: the app adds this part itself
        base = base[: -len("/chat/completions")]
    url = base + "/chat/completions"
    payload = {
        "model": settings.llm_model,
        "messages": messages,
        "temperature": temperature,
        "max_tokens": max_tokens,
    }
    if settings.llm_reasoning_effort:
        payload["reasoning_effort"] = settings.llm_reasoning_effort
    headers = {"Authorization": f"Bearer {settings.llm_api_key.strip()}", "Content-Type": "application/json"}

    timeout = settings.llm_timeout_seconds
    deadline = monotonic() + timeout
    try:
        with httpx.Client(transport=_transport, timeout=timeout) as client:
            response = client.post(url, headers=headers, json=payload)
            if retry_unavailable and response.status_code == 503 and "retry-after" not in response.headers:
                delay = uniform(1, 1.25)
                remaining = deadline - monotonic() - delay
                if remaining > 0:
                    logger.info("AI provider returned HTTP 503; retrying once")
                    sleep(delay)
                    response = client.post(url, headers=headers, json=payload, timeout=remaining)
    except httpx.TimeoutException:
        raise LLMError("The AI provider took too long to answer. Please try again.", 504)
    except httpx.HTTPError:
        raise LLMError("Could not reach the AI provider. Check the internet connection and LLM_BASE_URL.", 502)

    status = response.status_code
    if status >= 400:
        logger.warning("AI provider returned HTTP %s", status)
    if status in (401, 403):
        raise LLMError("The AI provider rejected the request. Check LLM_API_KEY and LLM_MODEL.", 502)
    if status == 404:
        raise LLMError("The AI provider does not know this model or address. Check LLM_MODEL and LLM_BASE_URL.", 502)
    if status == 429:
        raise LLMError("The free AI quota is used up for now. Please try again later.", 429)
    if status >= 400:
        raise LLMError(f"The AI provider returned an error (HTTP {status}).", 502)

    try:
        choice = response.json()["choices"][0]
        text = choice["message"]["content"]
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        raise LLMError("The AI provider sent an unexpected answer.", 502)
    text = text.strip() if isinstance(text, str) else ""
    if not text:
        if isinstance(choice, dict) and choice.get("finish_reason") == "length":
            raise LLMError(
                "The AI ran out of answer space before it finished thinking. "
                "Set LLM_REASONING_EFFORT=low in .env, or choose a smaller model.",
                502,
            )
        raise LLMError("The AI provider sent an empty answer.", 502)
    return text
