# Local Grammar Checker

A local, browser-based grammar checker with a three-row layout: type your text
in the top box, see the edits highlighted as a diff in the middle box, and read
the clean corrected text in the bottom box.

The model runs **fully locally** via [Ollama](https://ollama.com) (uses the Apple
Silicon GPU). The app talks to the model over the standard **OpenAI-compatible
API**, so you can point it at a real **vLLM** server later with no code changes —
see [Using vLLM instead](#using-vllm-instead).

```
Browser (static HTML/CSS/JS)
   │  POST /api/correct  { text, mode }
   ▼
FastAPI backend  (app/)            — prompt templates + word-level diff
   │  OpenAI client → /v1/chat/completions
   ▼
Ollama  (http://localhost:11434/v1)
```

## Prerequisites

- macOS (Apple Silicon recommended) with [Homebrew](https://brew.sh)
- Python 3.9+

## Setup

**1. Install Ollama and pull a model**

```sh
brew install ollama
ollama serve            # starts the server on http://localhost:11434
ollama pull qwen2.5:7b  # ~4.7 GB; use qwen2.5:3b for a faster, lighter model
```

**2. Install the app**

```sh
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env    # tweak MODEL_NAME / TEMPERATURE if you like
```

**3. Run**

```sh
./start.sh        # starts Ollama if needed + the app (background), prints the URL
```

Open <http://localhost:8000>. Stop it with `./stop.sh`.

Or run Uvicorn directly in the foreground (`Ctrl+C` to stop):

```sh
uvicorn app.main:app --reload --port 8000
```

## Usage

- Type or paste text in the top box, click **Correct** (or press **⌘/Ctrl + Enter**).
- Switch between **Grammar only** (fix mistakes, keep your wording) and
  **Clarity & style** (also rephrase for flow) with the toggle.
- The middle box highlights the edits — <ins>insertions</ins> and
  <del>deletions</del>. The bottom box shows the clean corrected text; use
  **Copy** to grab it.

## Stopping the server

If you launched with `./start.sh`, just run **`./stop.sh`** — it stops the app
gracefully (add `--with-ollama` to stop the Ollama server too). To do it by hand
instead, shut down **gracefully** so in-flight requests finish and the port is
released cleanly (avoid `kill -9`, which is a hard kill):

- **Foreground** (how `uvicorn` runs above): press **`Ctrl+C`** in its terminal —
  Uvicorn catches the signal and shuts down gracefully.
- **Background:** send `SIGTERM` (graceful, the default signal):
  ```sh
  pkill -f "uvicorn app.main:app"
  ```
  …or `kill <pid>` if you know the process id.

To stop Ollama as well:

- Unload the model from RAM but keep Ollama running: `ollama stop qwen2.5:7b`
- Stop the Ollama server itself: **`Ctrl+C`** in its terminal (if started with
  `ollama serve`), or `pkill ollama` / quit the menu-bar app.

## Configuration

All settings live in `.env` (see `.env.example`):

| Variable          | Default                        | Purpose                              |
| ----------------- | ------------------------------ | ------------------------------------ |
| `OPENAI_BASE_URL` | `http://localhost:11434/v1`    | OpenAI-compatible model endpoint     |
| `MODEL_NAME`      | `qwen2.5:7b`                   | Model tag the server knows           |
| `API_KEY`         | `ollama`                       | Dummy key (Ollama ignores it)        |
| `TEMPERATURE`     | `0.2`                          | Lower = more deterministic           |
| `MAX_INPUT_CHARS` | `8000`                         | Reject longer inputs                 |

## Using vLLM instead

The backend only speaks the OpenAI API, so switching to vLLM needs **no code
changes**. On a CUDA host:

```sh
vllm serve Qwen/Qwen2.5-7B-Instruct --port 8001
```

Then in `.env`:

```
OPENAI_BASE_URL=http://<gpu-host>:8001/v1
MODEL_NAME=Qwen/Qwen2.5-7B-Instruct
```

> vLLM targets NVIDIA CUDA GPUs. On Apple Silicon it is CPU-only and must be
> built from source, so Ollama is the recommended local engine on a Mac.

## Project layout

```
app/
  config.py     # env-based settings (pydantic-settings)
  corrector.py  # prompt templates + OpenAI-client model call
  diffing.py    # word-level diff via stdlib difflib
  main.py       # FastAPI routes + static file serving
static/
  index.html    # three-row UI
  app.js         # fetch + diff rendering
  styles.css
start.sh        # launch Ollama (if needed) + the app, with a health check
stop.sh         # gracefully stop the app (SIGTERM, then SIGKILL if needed)
```

## Troubleshooting

- **502 "Model request failed"** — Ollama isn't running. Start it with
  `ollama serve` and confirm `curl http://localhost:11434/v1/models` lists your model.
- **First correction is slow** — Ollama loads the model into memory on the first
  request; later ones are faster.
- **Model not found** — make sure `MODEL_NAME` matches a tag from `ollama list`.
