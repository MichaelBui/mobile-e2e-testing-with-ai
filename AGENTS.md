# Mobile E2E Testing With AI - Agent Instructions

## Project Structure

```
app/           Flutter Todo app (iOS + Android) - the app under test
e2e/
  flows/       Maestro YAML test flows (AI vision-first)
  scripts/     JavaScript bridge scripts for Maestro runScript
  server/      Python AI evaluation server
```

## Conventions

- All app source code inside `app/`; all E2E code inside `e2e/`
- Keep the Flutter app simple - it's a demo for the E2E testing, not the app itself
- Flutter widgets should have clean accessibility labels (avoid wrapping in redundant `Semantics` when the widget already provides the label)
- Use `Checkbox.semanticLabel` for unique accessibility per todo item
- Maestro flows should be readable by non-developers (YAML)
- AI evaluation logic lives in Python (`e2e/server/eval_server.py`); the JS script is a thin HTTP bridge
- Environment variables configure LLM endpoint, model, API key, and screenshots directory

## App Bundle ID

- iOS/Android: `com.example.todoApp`

## AI Vision Testing Architecture

Every meaningful UI interaction is verified by AI vision - not hard-coded text assertions:

1. Maestro performs a UI action (tap, type, navigate)
2. `waitForAnimationToEnd` ensures the screen is stable
3. `takeScreenshot` captures the current state
4. `runScript` calls `ai_evaluate.js` which POSTs to the Python eval server
5. The eval server reads the screenshot, base64-encodes it, and sends it to the vision LLM
6. The LLM evaluates TWO things: the specific assertion AND holistic screen quality
7. Response is structured JSON: `{result, assertion_pass, screen_ok, explanation, issues}`
8. `assertTrue` checks the result

## Maestro Notes

- `runScript` only accepts JavaScript (GraalJS sandbox)
- Env vars passed via `runScript.env` are accessed as direct JS variables (not `env.VAR`)
- Use `-e KEY=VALUE` on the `maestro test` command to pass env vars
- `takeScreenshot` saves PNG in the working directory where `maestro test` was run
- Use `waitForAnimationToEnd` after every screen transition
- Use `extendedWaitUntil` after `launchApp` for cold start reliability

## Running Tests

```bash
# Configure LLM endpoint (any OpenAI-compatible API with vision support)
export LLM_BASE_URL="https://generativelanguage.googleapis.com/v1beta/openai/"  # or http://localhost:1234/v1
export LLM_MODEL="gemini-3.1-flash-preview"
export LLAMA_TOKEN="your-gemini-api-key"

# One command: starts eval server, runs 11-step AI journey, shows results
make e2e

# Or run basic flows without AI
make e2e-basic
```

