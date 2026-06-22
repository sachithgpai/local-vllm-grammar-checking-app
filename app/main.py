"""FastAPI app: serves the static UI and the /api/correct endpoint.

The frontend and API share one origin, so no CORS config is needed.
"""
from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from app.config import settings
from app.corrector import SYSTEM_PROMPTS, correct_text
from app.diffing import diff_segments

BASE_DIR = Path(__file__).resolve().parent.parent
STATIC_DIR = BASE_DIR / "static"

app = FastAPI(title="Local Grammar Checker")


class CorrectRequest(BaseModel):
    text: str = Field(..., description="Raw text to correct")
    mode: str = Field("grammar", description="grammar | clarity")


class CorrectResponse(BaseModel):
    corrected: str
    segments: list[dict]
    mode: str


@app.get("/api/health")
def health():
    return {
        "status": "ok",
        "model": settings.model_name,
        "base_url": settings.openai_base_url,
    }


@app.post("/api/correct", response_model=CorrectResponse)
def correct(req: CorrectRequest):
    text = req.text.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Please enter some text to correct.")
    if len(text) > settings.max_input_chars:
        raise HTTPException(
            status_code=413,
            detail=f"Text is too long ({len(text)} chars). Max is {settings.max_input_chars}.",
        )

    mode = req.mode if req.mode in SYSTEM_PROMPTS else "grammar"
    try:
        corrected = correct_text(text, mode)
    except Exception as exc:  # surface model/connection errors to the UI
        raise HTTPException(
            status_code=502,
            detail=(
                f"Model request failed: {exc}. "
                f"Is the model server running at {settings.openai_base_url}?"
            ),
        )

    return CorrectResponse(
        corrected=corrected,
        segments=diff_segments(text, corrected),
        mode=mode,
    )


# Serve the static frontend at "/" (index.html). Registered last so the
# /api/* routes above take precedence.
app.mount("/", StaticFiles(directory=STATIC_DIR, html=True), name="static")
