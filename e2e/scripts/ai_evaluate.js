var llmBaseUrl = typeof LLM_BASE_URL !== 'undefined' ? LLM_BASE_URL : 'http://localhost:1234/v1';
var llmModel = typeof LLM_MODEL !== 'undefined' ? LLM_MODEL : 'default';
var assertion = typeof AI_ASSERTION !== 'undefined' ? AI_ASSERTION : 'The screen looks correct and functional';
var evalServer = typeof EVAL_SERVER !== 'undefined' ? EVAL_SERVER : 'http://localhost:5111';
var screenshotName = typeof SCREENSHOT_NAME !== 'undefined' ? SCREENSHOT_NAME : 'screen';

var response = http.post(evalServer + '/evaluate', {
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    screenshot_name: screenshotName,
    assertion: assertion,
    llm_base_url: llmBaseUrl,
    llm_model: llmModel
  })
});

var result = json(response.body);

output.ai_result = result.result;
output.ai_assertion_pass = String(result.assertion_pass);
output.ai_screen_ok = String(result.screen_ok);
output.ai_explanation = result.explanation;
output.ai_issues = result.issues ? result.issues.join('; ') : '';

console.log('AI Result: ' + output.ai_result);
console.log('Assertion Pass: ' + output.ai_assertion_pass);
console.log('Screen OK: ' + output.ai_screen_ok);
console.log('Explanation: ' + output.ai_explanation);
if (output.ai_issues) {
  console.log('Issues: ' + output.ai_issues);
}
