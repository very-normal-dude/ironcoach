"""Talks to an AI provider that offers an OpenAI-compatible chat API (Gemini, Groq, OpenRouter, ...).

Switching provider = changing LLM_BASE_URL, LLM_MODEL and LLM_API_KEY in .env. No code changes.
Error messages raised here are written to be shown to the app user: they never contain the API key.
"""
import asyncio
import json
import logging
from collections.abc import AsyncIterator
from random import uniform
from time import monotonic, sleep

import httpx

from app.config import settings

logger = logging.getLogger("ironcoach.llm")

# Tests replace this with httpx.MockTransport so no real network call is ever made.
_transport: httpx.MockTransport | None = None


class LLMError(Exception):
    def __init__(self, message: str, status_code: int = 502):
        super().__init__(message)
        self.message = message
        self.status_code = status_code


def is_configured() -> bool:
    return bool(settings.llm_api_key and settings.llm_model and settings.llm_base_url)


def _request_args(messages: list[dict], temperature: float, max_tokens: int):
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
    return url, headers, payload


def complete(
    messages: list[dict],
    temperature: float = 0.4,
    max_tokens: int = 700,
    *,
    retry_unavailable: bool = False,
) -> str:
    """Sends the chat messages and returns the model's text answer."""
    url, headers, payload = _request_args(messages, temperature, max_tokens)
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

    _check_status(response.status_code)
    return _completion_text(response)


def _check_status(status: int) -> None:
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


def _completion_text(response: httpx.Response) -> str:
    try:
        choice = response.json()["choices"][0]
        text = choice["message"]["content"]
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        raise LLMError("The AI provider sent an unexpected answer.", 502)
    text = text.strip() if isinstance(text, str) else ""
    if not text:
        raise _empty_answer(choice.get("finish_reason"))
    return text


def _empty_answer(finish_reason: str | None) -> LLMError:
    if finish_reason == "length":
        return LLMError(
            "The AI ran out of answer space before it finished thinking. "
            "Set LLM_REASONING_EFFORT=low in .env, or choose a smaller model.",
        )
    return LLMError("The AI provider sent an empty answer.")


async def stream(messages: list[dict], max_tokens: int = 700) -> AsyncIterator[str]:
    """Yield assistant text from provider SSE, ignoring role, reasoning and usage chunks."""
    url, headers, payload = _request_args(messages, 0.4, max_tokens)
    payload["stream"] = True
    timeout = settings.llm_timeout_seconds
    deadline = monotonic() + timeout
    try:
        async with asyncio.timeout(timeout), httpx.AsyncClient(transport=_transport, timeout=timeout) as client:
            for attempt in range(2):
                async with client.stream("POST", url, headers=headers, json=payload) as response:
                    retry = attempt == 0 and response.status_code == 503 and "retry-after" not in response.headers
                    if retry:
                        delay = uniform(1, 1.25)
                        retry = monotonic() + delay < deadline
                    if not retry:
                        _check_status(response.status_code)
                        async for text in _stream_text(response):
                            yield text
                        return
                logger.info("AI provider returned HTTP 503; retrying once")
                await asyncio.sleep(delay)
    except (TimeoutError, httpx.TimeoutException):
        raise LLMError("The AI provider took too long to answer. Please try again.", 504)
    except httpx.HTTPError:
        raise LLMError("Could not reach the AI provider. Check the internet connection and LLM_BASE_URL.", 502)


async def _stream_text(response: httpx.Response) -> AsyncIterator[str]:
    if "application/json" in response.headers.get("content-type", ""):
        await response.aread()
        yield _completion_text(response)
        return

    finish_reason = None
    has_text = finished = False
    async for line in response.aiter_lines():
        if not line.startswith("data:"):
            continue
        data = line[5:].strip()
        if not data:
            continue
        if data == "[DONE]":
            finished = True
            break
        try:
            frame = json.loads(data)
            if frame.get("error"):
                raise LLMError("The AI provider returned an error while replying.")
            choices = frame.get("choices", [])
            if not choices:
                continue
            choice = choices[0]
            finish_reason = choice.get("finish_reason") or finish_reason
            text = (choice.get("delta") or {}).get("content")
        except (ValueError, KeyError, TypeError, AttributeError):
            raise LLMError("The AI provider sent an unexpected answer.")
        if isinstance(text, str) and text:
            has_text = has_text or bool(text.strip())
            yield text
    if not finished and finish_reason is None:
        raise LLMError("The AI provider disconnected before finishing the reply.")
    if not has_text:
        raise _empty_answer(finish_reason)
