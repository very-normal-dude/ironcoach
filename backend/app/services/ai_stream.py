import json
import logging
from collections.abc import Callable
from contextlib import aclosing

from fastapi import HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel
from starlette.concurrency import run_in_threadpool

from app.services import ai_limits, llm

logger = logging.getLogger("ironcoach.ai_stream")
MEDIA_TYPE = "application/x-ndjson"
RESPONSES = {
    200: {
        "content": {
            MEDIA_TYPE: {
                "schema": {
                    "type": "string",
                    "description": "One JSON event per line. A done event contains the endpoint's JSON result.",
                },
                "example": '{"type":"delta","text":"Hello"}\n',
            }
        }
    }
}


def response(
    user_id: int,
    messages: list[dict],
    finish: Callable[[str], BaseModel],
    max_tokens: int = 700,
) -> StreamingResponse:
    ai_limits.count_request(user_id)

    async def events():
        chunks = []
        try:
            async with aclosing(llm.stream(messages, max_tokens=max_tokens)) as stream:
                async for text in stream:
                    chunks.append(text)
                    yield _event(type="delta", text=text)
            result = await run_in_threadpool(finish, "".join(chunks).strip())
            yield _event(type="done", result=result.model_dump(mode="json", exclude_unset=True))
        except llm.LLMError as error:
            yield _event(type="error", status_code=error.status_code, detail=error.message)
        except HTTPException as error:
            yield _event(type="error", status_code=error.status_code, detail=error.detail)
        except Exception as error:
            logger.warning("Could not finish streamed coach response (%s)", type(error).__name__)
            yield _event(type="error", status_code=500, detail="Could not finish the AI response.")

    return StreamingResponse(
        events(),
        media_type=MEDIA_TYPE,
        headers={"Cache-Control": "private, no-store, no-transform", "X-Accel-Buffering": "no"},
    )


def _event(**fields) -> str:
    return json.dumps(fields, ensure_ascii=False) + "\n"


def validated_advice(result) -> StreamingResponse:
    """Only finalised sections may be displayed, never raw provider selection tokens."""
    def events():
        for line in result.advice.splitlines(keepends=True):
            yield _event(type="delta", text=line)
        yield _event(type="done", result=result.model_dump(mode="json"))

    return StreamingResponse(events(), media_type=MEDIA_TYPE,
                             headers={"Cache-Control": "private, no-store, no-transform"})
