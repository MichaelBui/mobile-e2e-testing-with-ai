# Mobile E2E Testing With AI

> **Disclaimer:** This is a proof-of-concept demonstrating AI vision for E2E testing - catching visual issues that hard-coded assertions miss. Engineering best practices (app architecture, state management, etc.) are intentionally simplified and not part of the scope.

AI-powered E2E testing for mobile apps. Uses [Maestro](https://maestro.mobile.dev/) for UI automation and a vision-capable LLM to evaluate every screen state visually - the way a real user would look at the app.

## How It Works

```
Maestro flow -> UI action -> takeScreenshot -> ai_evaluate.js (HTTP POST)
  -> eval_server.py (reads PNG, base64 encodes, sends to vision LLM)
  -> LLM returns JSON: { result, assertion_pass, screen_ok, explanation, issues }
  -> Maestro assertTrue: result == "PASS"
```

Each step performs **dual evaluation**:

1. **Specific assertion** - does the screen match the expected state?
2. **Holistic screen check** - any layout issues, visual glitches, or accessibility problems?

Both must pass for the step to succeed.

## Project Structure

```
app/                   Flutter Todo app (the system under test)
e2e/
  flows/               Maestro YAML test flows
    ai_full_journey.yaml   11-step AI vision journey
    add_todo.yaml          Basic flow (no AI)
    complete_todo.yaml     Basic flow (no AI)
    filter_todos.yaml      Basic flow (no AI)
  scripts/
    ai_evaluate.js     JS bridge between Maestro and Python eval server
  server/
    eval_server.py     Python HTTP server that calls the vision LLM
Makefile               Build, install, test commands
```

## Prerequisites

- **macOS** with Xcode installed (for iOS simulator)
- **Flutter 3.41+** - `brew install --cask flutter`
- **Java 21** (Zulu) - `brew install --cask zulu21` (required by Maestro)
- **Maestro CLI** - `brew install maestro`
- **CocoaPods** - `brew install cocoapods`
- **Python 3.9+** - included with macOS or `brew install python3`
- **Vision-capable LLM** with an OpenAI-compatible API endpoint

Verify setup:

```bash
flutter doctor && maestro --version && java -version && python3 --version
```

## Quick Start

```bash
# 1. Boot an iOS simulator
xcrun simctl list devices available          # find a device UUID
xcrun simctl boot <DEVICE-UUID>              # boot it (or open Simulator.app)
xcrun simctl list devices booted             # verify it shows "(Booted)"

# 2. Build and install the app
make install                                 # runs: flutter pub get + build + simctl install

# 3. Configure your LLM and run AI tests
#    Environment variables override Makefile defaults — export before `make e2e`:
export LLM_BASE_URL="https://generativelanguage.googleapis.com/v1beta/openai/"
export LLM_MODEL="gemini-3.1-flash-preview"
export LLAMA_TOKEN="your-gemini-api-key"
#    Or use a local LLM (LM Studio / llama.cpp):
#    export LLM_BASE_URL="http://localhost:1234/v1" LLM_MODEL="your-model" LLAMA_TOKEN="no-key"
make e2e                                     # starts eval server, runs 11-step journey, shows results
```

`make e2e` validates prerequisites (API key, booted simulator), cleans stale screenshots, starts/stops the eval server automatically, and reports pass/fail with captured screenshots.

## Running Tests Manually

For debugging or development, run the eval server and Maestro separately:

```bash
# Terminal 1: eval server (using Google Gemini as example)
export LLM_BASE_URL="https://generativelanguage.googleapis.com/v1beta/openai/"
export LLM_MODEL="gemini-3.1-flash-preview"
export LLAMA_TOKEN="your-gemini-api-key"
make eval-server

# Terminal 2: Maestro flow
cd e2e && maestro test -e EVAL_SERVER=http://localhost:5111 flows/ai_full_journey.yaml
```

Basic flows (no LLM needed):

```bash
cd e2e && maestro test flows/add_todo.yaml
```

## Supported LLM Providers

Any OpenAI-compatible API with vision (image input) support works. Recommended:

**Google Gemini** (recommended - free tier available at [ai.google.dev](https://ai.google.dev)):

```bash
export LLM_BASE_URL="https://generativelanguage.googleapis.com/v1beta/openai/"
export LLM_MODEL="gemini-3.1-flash-preview"    # free tier, vision-capable
export LLAMA_TOKEN="your-gemini-api-key"             # get at ai.google.dev/aistudio
```

**Local AI** (e.g. [LM Studio](https://lmstudio.ai/), [llama.cpp](https://github.com/ggerganov/llama.cpp)):

```bash
export LLM_BASE_URL="http://localhost:1234/v1"       # LM Studio default port
export LLM_MODEL="your-local-vision-model"
export LLAMA_TOKEN="no-key"
```

## Configuration

All variables use Makefile `?=` (conditional assignment) - **environment variables always override Makefile defaults**. Export your values before running `make e2e`:

| Variable | Description |
|---|---|
| `LLM_BASE_URL` | OpenAI-compatible API base URL |
| `LLM_MODEL` | Vision-capable model name |
| `LLAMA_TOKEN` | API key (Makefile maps it to `LLM_API_KEY` internally) |
| `EVAL_PORT` | Eval server port (default: `5111`) |


## AI Response Format

```json
{
  "result": "PASS",
  "assertion_pass": true,
  "screen_ok": true,
  "explanation": "All UI elements match expected state, no visual issues found",
  "issues": []
}
```

- `result` = PASS only when both `assertion_pass` AND `screen_ok` are true
- `issues` = array of detected problems (layout, alignment, rendering, accessibility)

## Troubleshooting


| Problem                      | Fix                                                                         |
| ---------------------------- | --------------------------------------------------------------------------- |
| `No iOS simulator is booted` | `xcrun simctl boot <UUID>` or open Simulator.app                            |
| `LLM_API_KEY is not set`     | Set `LLM_BASE_URL`, `LLM_MODEL`, and `LLAMA_TOKEN` (see Quick Start step 3) |
| `HTTP Error 401`             | Verify your API key is valid for the LLM endpoint                           |
| App not found on launch      | Run `make install` first                                                    |
| Maestro timeout on element   | Cold start issue - try `make install && make e2e`                           |


