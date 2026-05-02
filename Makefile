EVAL_PORT ?= 5111
LLM_BASE_URL ?= https://llm.gigary.com/v1
LLM_MODEL ?= local/qwen3.6-35b-a3b:instruct-reasoning
LLM_API_KEY ?= $(LLAMA_TOKEN)
SCREENSHOTS_DIR ?= $(CURDIR)/e2e

.PHONY: help build install e2e e2e-basic eval-server eval-server-stop clean

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

build: ## Build the Flutter app for iOS simulator
	cd app && flutter pub get && flutter build ios --simulator

install: build ## Build and install on booted iOS simulator
	xcrun simctl install booted app/build/ios/iphonesimulator/Runner.app

eval-server: ## Start the AI evaluation server (foreground)
	@echo "Starting AI eval server on port $(EVAL_PORT)..."
	@echo "LLM: $(LLM_BASE_URL) / $(LLM_MODEL)"
	SCREENSHOTS_DIR="$(SCREENSHOTS_DIR)" \
	LLM_BASE_URL="$(LLM_BASE_URL)" \
	LLM_MODEL="$(LLM_MODEL)" \
	LLM_API_KEY="$(LLM_API_KEY)" \
	EVAL_PORT="$(EVAL_PORT)" \
	python3 -u e2e/server/eval_server.py

eval-server-stop: ## Stop the AI evaluation server
	@lsof -ti:$(EVAL_PORT) | xargs kill -9 2>/dev/null || true
	@echo "Eval server stopped"

e2e: ## Run all E2E tests with AI vision evaluation
	@if [ -z "$(LLM_API_KEY)" ]; then \
		echo ""; \
		echo "ERROR: No LLM API key found."; \
		echo ""; \
		echo "Fix: Configure your OpenAI-compatible LLM endpoint:"; \
		echo ""; \
		echo "  export LLM_BASE_URL=\"https://generativelanguage.googleapis.com/v1beta/openai/\""; \
		echo "  export LLM_MODEL=\"gemini-3.1-flash-preview\""; \
		echo "  export LLAMA_TOKEN=\"your-gemini-api-key\""; \
		echo ""; \
		echo "Then re-run: make e2e"; \
		echo ""; \
		exit 1; \
	fi
	@if ! xcrun simctl list devices booted 2>/dev/null | grep -q "(Booted)"; then \
		echo ""; \
		echo "ERROR: No iOS simulator is booted."; \
		echo ""; \
		echo "Fix: Open Simulator.app or boot one manually:"; \
		echo ""; \
		echo "  1. List available simulators:"; \
		echo "     xcrun simctl list devices available"; \
		echo ""; \
		echo "  2. Boot a simulator (pick an iPhone device ID from the list):"; \
		echo "     xcrun simctl boot <DEVICE-UUID>"; \
		echo ""; \
		echo "  3. Build and install the Flutter app:"; \
		echo "     make install"; \
		echo ""; \
		echo "  4. Re-run the tests:"; \
		echo "     make e2e"; \
		echo ""; \
		exit 1; \
	fi
	@echo ""
	@echo "============================================"
	@echo "  AI-Powered E2E Testing - Full Suite"
	@echo "============================================"
	@echo ""
	@echo "LLM Endpoint: $(LLM_BASE_URL)"
	@echo "LLM Model:    $(LLM_MODEL)"
	@echo "Eval Server:  http://localhost:$(EVAL_PORT)"
	@echo "Screenshots:  $(SCREENSHOTS_DIR)"
	@echo ""
	@# Clean stale screenshots from previous runs
	@rm -f $(SCREENSHOTS_DIR)/step*.png $(SCREENSHOTS_DIR)/ai_*.png
	@# Start eval server in background
	@lsof -ti:$(EVAL_PORT) | xargs kill -9 2>/dev/null || true
	@SCREENSHOTS_DIR="$(SCREENSHOTS_DIR)" \
	LLM_BASE_URL="$(LLM_BASE_URL)" \
	LLM_MODEL="$(LLM_MODEL)" \
	LLM_API_KEY="$(LLM_API_KEY)" \
	EVAL_PORT="$(EVAL_PORT)" \
	python3 -u e2e/server/eval_server.py &
	@sleep 2
	@echo "--------------------------------------------"
	@echo "  Running: AI Full Journey (11 steps)"
	@echo "--------------------------------------------"
	@cd e2e && maestro test \
		-e EVAL_SERVER=http://localhost:$(EVAL_PORT) \
		-e LLM_BASE_URL=$(LLM_BASE_URL) \
		-e "LLM_MODEL=$(LLM_MODEL)" \
		flows/ai_full_journey.yaml; \
	EXIT_CODE=$$?; \
	echo ""; \
	echo "--------------------------------------------"; \
	echo "  AI Evaluation Screenshots"; \
	echo "--------------------------------------------"; \
	ls -1 $(SCREENSHOTS_DIR)/step*.png 2>/dev/null | while read f; do \
		echo "  $$(basename $$f)"; \
	done; \
	echo ""; \
	echo "--------------------------------------------"; \
	if [ $$EXIT_CODE -eq 0 ]; then \
		echo "  RESULT: ALL TESTS PASSED"; \
	else \
		echo "  RESULT: SOME TESTS FAILED"; \
	fi; \
	echo "--------------------------------------------"; \
	echo ""; \
	lsof -ti:$(EVAL_PORT) | xargs kill -9 2>/dev/null || true; \
	exit $$EXIT_CODE

e2e-basic: ## Run basic E2E tests (no AI/LLM needed)
	@echo "Running basic Maestro flows..."
	cd e2e && maestro test flows/add_todo.yaml
	cd e2e && maestro test flows/complete_todo.yaml
	cd e2e && maestro test flows/filter_todos.yaml

clean: ## Remove generated screenshots and build artifacts
	rm -f e2e/step*.png e2e/ai_*.png
	cd app && flutter clean
