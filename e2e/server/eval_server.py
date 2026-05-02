import base64
import os
import re
from http.server import HTTPServer, BaseHTTPRequestHandler
import json
import urllib.request


SCREENSHOTS_DIR = os.environ.get("SCREENSHOTS_DIR", ".")
DEFAULT_LLM_BASE_URL = os.environ.get("LLM_BASE_URL", "http://localhost:1234/v1")
DEFAULT_LLM_MODEL = os.environ.get("LLM_MODEL", "default")
PORT = int(os.environ.get("EVAL_PORT", "5111"))

SYSTEM_PROMPT = """You are a senior mobile app QA tester performing visual inspection of a screenshot.

You MUST evaluate TWO things:
1. ASSERTION CHECK: Does the screenshot match the specific assertion provided?
2. HOLISTIC SCREEN CHECK: As a real user looking at the entire screen, are there any visual issues? Check for:
   - Layout problems (overlapping elements, cut-off text, misaligned items)
   - Missing or broken UI elements (icons not rendering, empty spaces where content should be)
   - Visual glitches (wrong colors, artifacts, rendering issues)
   - Accessibility concerns (text too small, poor contrast, touch targets too close)
   - Anything that looks "off" to a human eye

You MUST respond with ONLY a valid JSON object (no markdown, no code fences, no extra text):
{"result": "PASS" or "FAIL", "assertion_pass": true/false, "screen_ok": true/false, "explanation": "brief explanation", "issues": ["issue1", "issue2"] or []}

Rules:
- result is "PASS" only when BOTH assertion_pass AND screen_ok are true
- result is "FAIL" if either assertion_pass or screen_ok is false
- issues lists any visual problems found (empty array if none)
- Be strict about real visual defects, but ignore minor platform-specific styling (iOS status bar, etc.)"""


def find_screenshot(name: str) -> str | None:
    for root, _, files in os.walk(SCREENSHOTS_DIR):
        for f in files:
            if f.startswith(name) and f.endswith(".png"):
                return os.path.join(root, f)
    return None


def parse_llm_json(raw_text: str) -> dict:
    cleaned = raw_text.strip()

    fence_match = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", cleaned, re.DOTALL)
    if fence_match:
        cleaned = fence_match.group(1)

    think_match = re.search(r"</think>\s*(.*)", cleaned, re.DOTALL)
    if think_match:
        cleaned = think_match.group(1).strip()

    json_match = re.search(r"\{.*\}", cleaned, re.DOTALL)
    if json_match:
        return json.loads(json_match.group(0))

    raise ValueError(f"No valid JSON found in LLM response: {raw_text[:200]}")


def call_llm(base_url: str, model: str, assertion: str, image_b64: str) -> dict:
    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": f"Assertion to verify: {assertion}"},
                    {
                        "type": "image_url",
                        "image_url": {"url": f"data:image/png;base64,{image_b64}"},
                    },
                ],
            },
        ],
        "max_tokens": 500,
        "temperature": 0.1,
    }

    api_key = os.environ.get("LLM_API_KEY", "no-key")
    req = urllib.request.Request(
        f"{base_url}/chat/completions",
        data=json.dumps(payload).encode(),
        headers={
            "Content-Type": "application/json",
            "Authorization": f"Bearer {api_key}",
        },
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        return json.loads(resp.read())


class EvalHandler(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path != "/evaluate":
            self.send_error(404)
            return

        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length))

        screenshot_name = body.get("screenshot_name", "screen")
        assertion = body.get("assertion", "The screen looks correct")
        llm_base_url = body.get("llm_base_url", DEFAULT_LLM_BASE_URL)
        llm_model = body.get("llm_model", DEFAULT_LLM_MODEL)

        screenshot_path = find_screenshot(screenshot_name)
        if not screenshot_path:
            self._respond(400, {
                "error": f"Screenshot '{screenshot_name}' not found in {SCREENSHOTS_DIR}",
                "result": "ERROR",
            })
            return

        with open(screenshot_path, "rb") as f:
            image_b64 = base64.b64encode(f.read()).decode()

        try:
            llm_response = call_llm(llm_base_url, llm_model, assertion, image_b64)
            ai_text = llm_response["choices"][0]["message"]["content"].strip()
            print(f"[eval-server] Raw LLM response: {ai_text[:300]}")

            ai_json = parse_llm_json(ai_text)

            result = ai_json.get("result", "FAIL").upper()
            if result not in ("PASS", "FAIL"):
                result = "FAIL"

            self._respond(200, {
                "result": result,
                "assertion_pass": ai_json.get("assertion_pass", result == "PASS"),
                "screen_ok": ai_json.get("screen_ok", True),
                "explanation": ai_json.get("explanation", ""),
                "issues": ai_json.get("issues", []),
                "screenshot": screenshot_path,
            })
        except Exception as e:
            print(f"[eval-server] Error: {e}")
            self._respond(500, {
                "error": str(e),
                "result": "ERROR",
                "explanation": str(e),
                "issues": [str(e)],
            })

    def _respond(self, code: int, body: dict):
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(body).encode())

    def log_message(self, fmt, *args):
        print(f"[eval-server] {fmt % args}")


if __name__ == "__main__":
    print(f"AI Evaluation Server starting on port {PORT}")
    print(f"Screenshots dir: {SCREENSHOTS_DIR}")
    print(f"Default LLM: {DEFAULT_LLM_BASE_URL} / {DEFAULT_LLM_MODEL}")
    print("Output format: JSON structured (result, assertion_pass, screen_ok, issues)")
    server = HTTPServer(("localhost", PORT), EvalHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down.")
        server.server_close()
