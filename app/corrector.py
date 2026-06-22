"""Prompt templates and the model call that produces corrected text.

Uses the official OpenAI client pointed at the local server (Ollama by
default). Because it only speaks the OpenAI API, the same code works against
a real vLLM server with no changes.
"""
from openai import OpenAI

from app.config import settings

_client = OpenAI(
    base_url=settings.openai_base_url,
    api_key=settings.api_key,
    timeout=settings.request_timeout,
)

_SHARED_RULES = (
    "Output ONLY the corrected text — no preamble, no explanations, no surrounding "
    "quotation marks, no markdown. Preserve the original line breaks and paragraph "
    "structure. If the text is already correct, return it unchanged."
)

SYSTEM_PROMPTS = {
    "grammar": (
        "You are a meticulous proofreader. Fix only grammar, spelling, punctuation, "
        "and capitalization mistakes. Preserve the author's wording, tone, and meaning; "
        "do not rephrase or restyle sentences that are already correct. " + _SHARED_RULES
    ),
    "clarity": (
        "You are a skilled copy editor. Fix grammar, spelling, and punctuation, and also "
        "rephrase for clarity, concision, and natural flow while preserving the author's "
        "original meaning and intent. " + _SHARED_RULES
    ),
}

DEFAULT_MODE = "grammar"


def _clean(text: str) -> str:
    text = text.strip()
    # Models sometimes wrap the whole answer in matching quotes; drop one pair.
    if len(text) >= 2 and text[0] in "\"'“" and text[-1] in "\"'”":
        text = text[1:-1].strip()
    return text


def correct_text(text: str, mode: str = DEFAULT_MODE) -> str:
    system_prompt = SYSTEM_PROMPTS.get(mode, SYSTEM_PROMPTS[DEFAULT_MODE])
    response = _client.chat.completions.create(
        model=settings.model_name,
        messages=[
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": text},
        ],
        temperature=settings.temperature,
    )
    return _clean(response.choices[0].message.content or "")
