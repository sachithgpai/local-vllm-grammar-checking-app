"""Application settings, loaded from environment / .env file.

The app talks to any OpenAI-compatible server. Defaults point at a local
Ollama instance; switching to a real vLLM server is a one-line .env change
(see .env.example).
"""
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
        # `model_name` collides with pydantic's protected "model_" namespace;
        # disabling the guard keeps the env var nicely named MODEL_NAME.
        protected_namespaces=(),
    )

    # OpenAI-compatible endpoint of the model server.
    openai_base_url: str = "http://localhost:11434/v1"
    # Model tag/name as the server knows it.
    model_name: str = "qwen2.5:7b"
    # Ollama ignores this, but the OpenAI client requires a non-empty value.
    api_key: str = "ollama"
    # Low temperature => deterministic, conservative corrections.
    temperature: float = 0.2
    # Per-request timeout (seconds) for the model call.
    request_timeout: float = 120.0
    # Reject inputs longer than this many characters.
    max_input_chars: int = 8000


settings = Settings()
