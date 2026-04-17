# DOC-040: Integrations and Any-Location Access

## 1. Identification

- Document ID: `DOC-040`
- Version: `1.21.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`

## 2. Purpose

Define standard methods to run local LLM and agent tooling from any folder, and integrate external tools via local APIs.

## 3. Any-Location Access for llama.cpp

Run once per PowerShell session:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-llama-env.ps1"
```

Outcome:

1. Adds `D:\DnA AI\llama.cpp\bin` to current session `PATH`
2. Sets `LLAMA_MODELS_DIR`

Python-first equivalent:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" env-llama
python "D:\DnA AI\scripts\dna_ai.py" models --numbered
python "D:\DnA AI\scripts\dna_ai.py" chat
```

## 4. Any-Location Access for Agent Tooling

Run once per PowerShell session:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-agent-env.ps1"
```

Outcome:

1. Adds local package/script paths for `worktrunk`, `aider`, and `opencode`
2. Sets session variables:
   - `DNA_WORKTRUNK_EXE`
   - `DNA_AIDER_EXE`
   - `DNA_OPENCODE_EXE`

Verify:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\find-agent-tools.ps1"
python "D:\DnA AI\scripts\dna_ai.py" env-agent
```

## 5. OpenAI-Compatible Local API Integration

### 5.1 Start server

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1" -Alias "local-llm"
```

### 5.2 Call API

```powershell
curl http://127.0.0.1:8080/v1/chat/completions `
  -H "Content-Type: application/json" `
  -d "{\"model\":\"local-llm\",\"messages\":[{\"role\":\"user\",\"content\":\"Hello\"}]}"
```

### 5.3 Multi-model local API serving (parallel llama.cpp instances)

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server start `
  --project-root "D:\DnA AI" `
  --model "Qwen3-Coder-30B-A3B-Instruct-Q5_K_M" `
  --model "WideSeek-R1-4b.Q5_K_M" `
  --base-port 8161 `
  --performance-profile dynamic-max
```

Lifecycle commands:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server status --project-root "D:\DnA AI"
python "D:\DnA AI\scripts\dna_ai.py" multi-server stop --project-root "D:\DnA AI"
```

Runtime tracking file:

1. `D:\DnA AI\runtime\config\llama-multi-runtime.json`

## 6. Orchestrator Integration Pattern

For local multi-agent runs:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Evaluate task decomposition quality" `
  -Mode local-server `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm"
```

For offline/simulation runs:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Dry run orchestration" `
  -Mode simulate
```

## 7. Worktree Integration Pattern

Create isolated branch/worktree for an agent task:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-agent-worktree.ps1" `
  -TaskName "build-browser-tooling" `
  -AgentName "executor"
```

List active worktrees:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-agent-worktrees.ps1"
```

## 8. Memory Integration Pattern (Phase 2)

Memory API style operations:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action stats
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action search -Query "orchestrator"
```

Memory paths:

1. `D:\DnA AI\memory\long_term\episodic-memory.jsonl`
2. `D:\DnA AI\memory\long_term\procedural-memory.jsonl`
3. `D:\DnA AI\memory\long_term\compression-index.json`
4. `D:\DnA AI\memory\short_term\recent-context.json`

## 9. Skill Integration Pattern (Phase 2)

Skill catalog:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-agent-skills.ps1"
```

Orchestrator role prompts automatically include active skill snippets from:

- `D:\DnA AI\agents\skills\`

## 10. Tool Router and Browser Integration Pattern (Phase 3)

Policy-based tool invocation:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\invoke-tool-router.ps1" `
  -ToolName "browser.search" `
  -TaskId "phase3-demo" `
  -JsonPayload "{\"query\":\"llama.cpp orchestration\",\"top_k\":3}"
```

Browser worker orchestration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-browser-agent.ps1" `
  -Query "local ai browser automation"
```

Browser integration output includes `structured_evidence` with:

1. `extracted_facts`
2. `risk_flags`
3. `confidence`

Tool logs:

1. `D:\DnA AI\runtime\logs\tool-calls.jsonl`
2. `D:\DnA AI\runtime\logs\tool-budget.json`

Visual mission-control dashboard:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\launch-control-center.ps1" `
  -ProjectRoot "D:\DnA AI" `
  -Port 8090
```

Multi-tab web-page launch:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\launch-control-center.ps1" `
  -ProjectRoot "D:\DnA AI" `
  -Port 8090 `
  -OpenAllTabs
```

Direct server launch:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-visual-dashboard.ps1" `
  -Port 8090 `
  -OpenBrowser
```

Dashboard endpoints:

1. `http://127.0.0.1:8090/settings.html` (Welcome Home with project status + full activate/deactivate controls)
2. `http://127.0.0.1:8090/mission.html`
3. `http://127.0.0.1:8090/terminal.html`
4. `http://127.0.0.1:8090/api/status`
5. `http://127.0.0.1:8090/api/health`
6. `http://127.0.0.1:8090/api/project/activate` (POST)
7. `http://127.0.0.1:8090/api/project/launch-activity` (POST)
8. `http://127.0.0.1:8090/api/project/deactivate` (POST)
9. `http://127.0.0.1:8090/api/project/terminate` (POST)

Launch Activity integration pattern:

1. Set activity in Home page (`interaction-session`, `research-sprint`, `trading-runtime`).
2. Trigger launch via `POST /api/project/launch-activity`.
3. Runtime starts multiple local `llama-server` instances by mode policy (different model purpose sets and max-live-model count per profile).

Terminal security policy source:

1. `D:\DnA AI\governance\control-center-terminal-policy.json`
2. `http://127.0.0.1:8090/api/security`

If token mode is enabled in policy:

1. Set env var `DNA_CONTROL_CENTER_TOKEN`
2. Send header `X-DNA-Token` with terminal API calls

Quality-gate integration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-quality-audit.ps1" `
  -IncludeDashboardSmoke `
  -FailOnIssues
```

Git pre-push integration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-git-quality-hook.ps1" -Force
```

Dashboard regression integration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\capture-dashboard-revision.ps1" -RevisionTag "candidate"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\compare-dashboard-revisions.ps1" `
  -BaselineTag "stage-03" `
  -CandidateTag "candidate" `
  -AsJson
```

Live-trading readiness integration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1" -AsJson
```

## 11. Operator Mode and Queue Integration Pattern (Phase 4)

Set operating mode:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-operator-mode.ps1" -Mode scheduled
```

Queue and process tasks:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\submit-operator-task.ps1" `
  -Task "Analyse retrieval quality" `
  -ExecutionMode simulate `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm" `
  -EnableRepair `
  -MaxRepairCycles 2 `
  -Persona conservative
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\process-operator-queue.ps1" -MaxTasks 3
```

Resume interrupted job:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\resume-multi-agent-task.ps1" -JobId "job-YYYYMMDD-HHMMSS"
```

Queue state paths:

1. `D:\DnA AI\runtime\config\operator-mode.json`
2. `D:\DnA AI\runtime\config\operator-queue.json`
3. `D:\DnA AI\runtime\config\persona-profile.json`
4. `D:\DnA AI\runtime\config\bridge-registry.json`
5. `D:\DnA AI\runtime\logs\bridge-decisions.jsonl`
6. `D:\DnA AI\runtime\logs\repair-cycle.jsonl`

## 12. Connector and Platform Expansion Pattern Integration (Phase 5)

Register and list connectors:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\register-connector.ps1" `
  -Name "docs-root" `
  -Type filesystem `
  -Source "D:\DnA AI\documentation" `
  -Enabled $true `
  -Tags @("docs","local")
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-connectors.ps1"
```

Ingest and query connector context:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\ingest-connector-content.ps1" `
  -ConnectorName "documentation-files" `
  -MaxFiles 12 `
  -MaxCharsPerItem 1800
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\query-ingestion-context.ps1" `
  -Query "operator mode queue" `
  -TopK 5
```

Run expansion patterns:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-onyx-lite-pipeline.ps1" `
  -Task "Synthesize governance checklist from connector context" `
  -Mode simulate
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-openhands-lite-cycle.ps1" `
  -Task "Iteratively improve deployment plan" `
  -Iterations 2 `
  -Mode simulate
```

Runtime path:

1. `D:\DnA AI\runtime\ingestion\connector-items.jsonl`
2. `D:\DnA AI\runtime\ingestion\knowledge-index.json`

## 13. Event Trigger and Autonomous PR Governance Integration (Phase 6)

Enable provider trigger:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\register-event-trigger.ps1" `
  -Name "github-pr-comments" `
  -Provider github `
  -EventTypes @("issue_comment","pull_request_review") `
  -Enabled $true
```

Queue and process event:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\enqueue-event.ps1" `
  -Provider github `
  -EventType issue_comment `
  -TaskHint "Review PR comment and propose updates" `
  -PayloadJson "{\"repository\":\"DnA_AI\"}" `
  -SourceId "github#123"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\process-event-queue.ps1" `
  -MaxEvents 3 `
  -ExecutionMode simulate `
  -Force
```

Validate and generate governed PR brief:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\validate-autonomous-pr.ps1" `
  -BranchName "auto/p6-demo" `
  -BaseBranch "main" `
  -Title "P6 automation rollout" `
  -Description "Phase P6 governance and trigger integration." `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")

powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-autonomous-pr-brief.ps1" `
  -Title "P6 automation rollout" `
  -Summary "Phase P6 event workflow implementation." `
  -Phase "P6" `
  -BranchName "auto/p6-demo" `
  -TriggerSource github `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")
```

Runtime path:

1. `D:\DnA AI\runtime\events\event-queue.json`
2. `D:\DnA AI\runtime\events\pr-requests\`

## 14. Trading Track Integration Pattern (Phase 7)

Generate sample data and run backtest:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\import-market-data.ps1" `
  -GenerateSample `
  -Points 320
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-backtest.ps1" `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
```

Execute simulated or demo cycle via MT5 adapter abstraction:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-cycle.ps1" `
  -Mode sim `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
```

Enable provider-based forecast adapter (TiRex with baseline fallback):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-forecast-provider.ps1" `
  -Enabled $true `
  -Provider tirex `
  -FallbackProvider baseline `
  -Mode forecast-priority `
  -MinConfidence 0.45 `
  -Window 96
```

Optional first-time runtime dependency setup:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai -InstallRuntime
```

Inspect forecast output:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-forecast-signal.ps1" `
  -Provider tirex `
  -FallbackProvider baseline `
  -AsJson
```

Run full validation suite and inspect status:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-validation-suite.ps1"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-trading-status.ps1" -LastTrades 10
```

Configure and run news adapter integration:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-news-policy.ps1" `
  -Enabled $true `
  -MinConfidence 0.55 `
  -HighImpactBlackoutMinutes 45
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\add-news-event.ps1" `
  -Title "CPI surprise increases gold volatility" `
  -Source "manual"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-news-signal.ps1" -AsJson
```

Core files:

1. `D:\DnA AI\trading\mt5\adapter.psm1`
2. `D:\DnA AI\trading\engine\trading-core.psm1`
3. `D:\DnA AI\trading\config\risk-policy.json`
4. `D:\DnA AI\trading\config\forecast-policy.json`
5. `D:\DnA AI\trading\config\news-policy.json`
6. `D:\DnA AI\trading\news\news-core.psm1`
7. `D:\DnA AI\trading\forecast\forecast_adapter.py`
8. `D:\DnA AI\trading\gates\gate-status.json`

Forecast runtime note:

1. `TiRex` may require additional Python runtime setup on Windows; if unavailable, keep fallback as `baseline`.
2. `Moirai` requires `uni2ts` setup and is wired as a hook provider.

## 15. Benchmark and Promotion Governance Pattern

Build benchmark evidence and evaluate promotion eligibility:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-candidate-profile.ps1" `
  -BenchmarkReport "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

For a local API-backed benchmark run against `llama-server` with one alias routed to all roles:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -ExecutionMode local-server `
  -ApiBaseUrl "http://127.0.0.1:8091/v1" `
  -ModelAlias "local-llm" `
  -UseSingleModelAlias `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

Governance files:

1. `D:\DnA AI\governance\candidate-promotion-policy.json`
2. `D:\DnA AI\runtime\benchmarks\*.json`

## 16. Security and Access Notes

1. Keep server host `127.0.0.1` for local-only access unless explicitly required.
2. If exposing beyond localhost, enforce API key and network controls.
3. Keep autonomous tooling behind allowlists and policy checks.
4. Do not persist secrets in plain-text project files.
5. Keep `Gate D` in `locked` status unless manual live-trading authorization is documented.

## 17. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial integration and any-location guide |
| 1.1.0   | 2026-04-14 | Team   | Added agent-tool environment setup, detection, orchestrator, and worktree integration patterns |
| 1.2.0   | 2026-04-14 | Team   | Added memory API and skill integration patterns for Phase 2 |
| 1.3.0   | 2026-04-14 | Team   | Added Phase 3 policy-based tool router and browser integration patterns |
| 1.4.0   | 2026-04-14 | Team   | Added Phase 4 operator mode, queue processing, and resume integration patterns |
| 1.5.0   | 2026-04-14 | Team   | Added queue execution metadata and runtime config path references for operator workflows |
| 1.6.0   | 2026-04-14 | Team   | Added Phase 5 connector ingestion and Onyx/OpenHands-lite integration patterns |
| 1.7.0   | 2026-04-14 | Team   | Added Phase 6 Slack/Linear/GitHub-ready event trigger and autonomous PR governance integrations |
| 1.8.0   | 2026-04-14 | Team   | Added Phase 7 MT5 trading-track integration and gate lifecycle operation patterns |
| 1.9.0   | 2026-04-14 | Team   | Added Phase 7 forecast adapter integration (TiRex/Moirai hooks with baseline fallback controls) |
| 1.10.0  | 2026-04-14 | Team   | Added forecast-model installation integration for local `Models\` lifecycle control |
| 1.11.0  | 2026-04-14 | Team   | Added Phase 8 integration patterns for persona/bridge controls, news adapter operations, and benchmark-based promotion governance |
| 1.12.0  | 2026-04-14 | Team   | Added integration pattern for local visual mission-control dashboard and status endpoints |
| 1.13.0  | 2026-04-14 | Team   | Added app-style launcher integration and updated dashboard mapping to settings/mission/terminal multi-page control center |
| 1.14.0  | 2026-04-14 | Team   | Added multi-tab control-center launch option for opening all dashboard pages together in browser workflow |
| 1.15.0  | 2026-04-14 | Team   | Added terminal-policy security integration, quality-gate automation commands, dashboard regression workflow, and live-trading readiness integration |
| 1.16.0  | 2026-04-14 | Team   | Added local-server benchmark integration pattern with execution-mode and single-model-alias routing for readiness evidence |
| 1.17.0  | 2026-04-14 | Team   | Updated control-center integration for Welcome Home status view and full project activate/deactivate runtime API flow |
| 1.18.0  | 2026-04-14 | Team   | Added project terminate runtime API integration and Home terminate control behavior |
| 1.19.0  | 2026-04-14 | Team   | Added launch-activity integration endpoint and mode-specific multi-model launch behavior |
| 1.20.0  | 2026-04-17 | Team   | Added Python-first integration pattern via `scripts\dna_ai.py` with native runtime commands and full PowerShell bridge support |
| 1.21.0  | 2026-04-17 | Team   | Added Python multi-server integration pattern for concurrent llama.cpp model serving with runtime status/stop controls |
