# DOC-030: Operations Runbook

## 1. Identification

- Document ID: `DOC-030`
- Version: `1.24.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`

## 2. Purpose

Provide a repeatable runbook for:

1. Local `llama.cpp` chat and API serving
2. Agent tooling discovery (`worktrunk`, `aider`, `opencode`, `codex`)
3. Multi-agent orchestration (planner/executor/reviewer)
4. Isolated git worktree workflow for parallel agent sessions

Default runtime profile is `dynamic-max` (adaptive GPU + CPU + RAM).

## 3. Operational Scripts

Python control-plane script:

- `D:\DnA AI\scripts\dna_ai.py`

Core LLM scripts:

- `D:\DnA AI\scripts\set-llama-env.ps1`
- `D:\DnA AI\scripts\find-gguf-model.ps1`
- `D:\DnA AI\scripts\run-local-chat.ps1`
- `D:\DnA AI\scripts\start-local-server.ps1`
- `D:\DnA AI\scripts\open-llama-shell.ps1`

Phase 1 agent scripts:

- `D:\DnA AI\scripts\set-agent-env.ps1`
- `D:\DnA AI\scripts\find-agent-tools.ps1`
- `D:\DnA AI\scripts\run-multi-agent-task.ps1`
- `D:\DnA AI\scripts\new-agent-worktree.ps1`
- `D:\DnA AI\scripts\list-agent-worktrees.ps1`

Phase 2 memory and skills scripts:

- `D:\DnA AI\scripts\memory-api.ps1`
- `D:\DnA AI\scripts\list-agent-skills.ps1`
- `D:\DnA AI\scripts\measure-context-efficiency.ps1`

Phase 3 tooling and browser scripts:

- `D:\DnA AI\scripts\invoke-tool-router.ps1`
- `D:\DnA AI\scripts\run-browser-agent.ps1`
- `D:\DnA AI\scripts\start-visual-dashboard.ps1`
- `D:\DnA AI\scripts\launch-control-center.ps1`
- `D:\DnA AI\scripts\run-dashboard-smoke.ps1`
- `D:\DnA AI\scripts\capture-dashboard-revision.ps1`
- `D:\DnA AI\scripts\compare-dashboard-revisions.ps1`
- `D:\DnA AI\scripts\view-tool-log.ps1`

Phase 4 operator mode and recovery scripts:

- `D:\DnA AI\scripts\set-operator-mode.ps1`
- `D:\DnA AI\scripts\get-operator-status.ps1`
- `D:\DnA AI\scripts\resume-multi-agent-task.ps1`
- `D:\DnA AI\scripts\submit-operator-task.ps1`
- `D:\DnA AI\scripts\process-operator-queue.ps1`
- `D:\DnA AI\scripts\run-operator-console.ps1`

Phase 5 connector and platform-expansion scripts:

- `D:\DnA AI\scripts\register-connector.ps1`
- `D:\DnA AI\scripts\list-connectors.ps1`
- `D:\DnA AI\scripts\ingest-connector-content.ps1`
- `D:\DnA AI\scripts\query-ingestion-context.ps1`
- `D:\DnA AI\scripts\list-platform-patterns.ps1`
- `D:\DnA AI\scripts\run-onyx-lite-pipeline.ps1`
- `D:\DnA AI\scripts\run-openhands-lite-cycle.ps1`

Phase 6 org automation and governance scripts:

- `D:\DnA AI\scripts\register-event-trigger.ps1`
- `D:\DnA AI\scripts\list-event-triggers.ps1`
- `D:\DnA AI\scripts\enqueue-event.ps1`
- `D:\DnA AI\scripts\process-event-queue.ps1`
- `D:\DnA AI\scripts\run-org-automation-cycle.ps1`
- `D:\DnA AI\scripts\validate-autonomous-pr.ps1`
- `D:\DnA AI\scripts\new-autonomous-pr-brief.ps1`

Phase 7 trading-track scripts:

- `D:\DnA AI\scripts\import-market-data.ps1`
- `D:\DnA AI\scripts\run-trading-backtest.ps1`
- `D:\DnA AI\scripts\run-trading-cycle.ps1`
- `D:\DnA AI\scripts\run-trading-validation-suite.ps1`
- `D:\DnA AI\scripts\update-trading-gate.ps1`
- `D:\DnA AI\scripts\get-trading-status.ps1`
- `D:\DnA AI\scripts\install-forecast-models.ps1`
- `D:\DnA AI\scripts\run-forecast-signal.ps1`
- `D:\DnA AI\scripts\set-forecast-provider.ps1`

Phase 8 neural-mesh, persona, news, and benchmark scripts:

- `D:\DnA AI\scripts\set-persona-profile.ps1`
- `D:\DnA AI\scripts\get-persona-profile.ps1`
- `D:\DnA AI\scripts\get-neural-mesh-status.ps1`
- `D:\DnA AI\scripts\run-news-signal.ps1`
- `D:\DnA AI\scripts\set-news-policy.ps1`
- `D:\DnA AI\scripts\add-news-event.ps1`
- `D:\DnA AI\scripts\run-platform-benchmarks.ps1`
- `D:\DnA AI\scripts\evaluate-candidate-profile.ps1`
- `D:\DnA AI\scripts\run-quality-audit.ps1`
- `D:\DnA AI\scripts\install-git-quality-hook.ps1`
- `D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1`

Launchers:

- `D:\DnA AI\Open-llama.cpp-Terminal.cmd`
- `D:\DnA AI\Open-DnA-Python-Control.cmd`
- `D:\DnA AI\Open llama.cpp Terminal.lnk`

### 3.1 Python-First Control Plane

Use the Python entrypoint to run core workflows and bridge all legacy PowerShell scripts:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" models --numbered
python "D:\DnA AI\scripts\dna_ai.py" open-shell
python "D:\DnA AI\scripts\dna_ai.py" server --alias "local-llm"
python "D:\DnA AI\scripts\dna_ai.py" script run-dashboard-smoke.ps1 -- --Port 8215 --AsJson
```

## 4. Standard LLM Sequence

### Step 1: Configure LLM session

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-llama-env.ps1"
```

### Step 2: Check available models

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\find-gguf-model.ps1"
```

### Step 3: Run interactive chat

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1"
```

### Step 4: Start local API server

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1"
```

Default endpoint:

- `http://127.0.0.1:8080`

### Step 5: Start multiple local model servers together (Python control plane)

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server start `
  --project-root "D:\DnA AI" `
  --model "Qwen3-Coder-30B-A3B-Instruct-Q5_K_M" `
  --model "WideSeek-R1-4b.Q5_K_M" `
  --base-port 8161 `
  --performance-profile dynamic-max
```

Check multi-server status:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server status --project-root "D:\DnA AI"
```

Stop tracked multi-server instances:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server stop --project-root "D:\DnA AI"
```

## 5. Agent Toolchain Sequence (Phase 1)

### Step 1: Configure agent tool paths in current session

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-agent-env.ps1"
```

### Step 2: Validate tool availability

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\find-agent-tools.ps1"
```

Expected tools:

1. `worktrunk`
2. `aider`
3. `opencode`
4. `codex`

## 6. Multi-Agent Orchestrator Run

### 6.1 Simulated mode (no server required)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Validate repository startup flow" `
  -Mode simulate
```

### 6.2 Local-server mode (requires running llama-server)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Review and improve script reliability" `
  -Mode local-server `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm"
```

### 6.3 Bounded self-repair with persona-aware orchestration

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Repair and validate queue-processing edge cases" `
  -Mode simulate `
  -EnableRepair `
  -MaxRepairCycles 3 `
  -Persona balanced
```

### 6.4 Check neural bridge and repair logs

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-neural-mesh-status.ps1" -TopBridges 10
```

Job outputs are stored in:

- `D:\DnA AI\runtime\jobs\<job-id>\`

## 7. Memory and Skills Operations (Phase 2)

### 7.1 View registered skills

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-agent-skills.ps1"
```

### 7.2 Memory status

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action stats
```

### 7.3 Search memory by query

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" `
  -Action search `
  -Query "worktree isolation and review flow"
```

### 7.4 Measure context/token efficiency

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\measure-context-efficiency.ps1" -RecentJobs 5
```

### 7.5 Maintain and promote memory entries

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action maintain
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action promote
```

## 8. Tool Router and Browser Operations (Phase 3)

### 8.1 Run a policy-checked tool call

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\invoke-tool-router.ps1" `
  -ToolName "browser.search" `
  -TaskId "tool-test-01" `
  -JsonPayload "{\"query\":\"local multi agent memory patterns\",\"top_k\":3}"
```

### 8.2 Run browser agent end-to-end (search + first page fetch)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-browser-agent.ps1" `
  -Query "tool routing policy patterns"
```

Browser-agent output includes `structured_evidence` with:

1. `extracted_facts`
2. `risk_flags`
3. `confidence`

### 8.3 View recent tool log entries

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\view-tool-log.ps1" -Last 20
```

### 8.4 Launch visual mission-control dashboard

Recommended app-style launcher:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\launch-control-center.ps1" `
  -ProjectRoot "D:\DnA AI" `
  -Port 8090
```

Open all control-center pages in browser tabs:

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

Control-center pages:

1. `http://127.0.0.1:8090/settings.html` (Welcome Home with project status + full activate/deactivate controls)
2. `http://127.0.0.1:8090/mission.html`
3. `http://127.0.0.1:8090/terminal.html`
4. `http://127.0.0.1:8090/api/status`
5. `http://127.0.0.1:8090/api/health`
6. `http://127.0.0.1:8090/api/project/activate` (POST)
7. `http://127.0.0.1:8090/api/project/launch-activity` (POST)
8. `http://127.0.0.1:8090/api/project/deactivate` (POST)
9. `http://127.0.0.1:8090/api/project/terminate` (POST)

Project Modes now include mode-specific launch policies:

1. `interaction`: up to 2 live models for coding/review interaction
2. `research`: up to 2 live models for research/vision/memory workflow
3. `trading`: up to 3 live models for trading/forecast/review workflow

## 9. Worktree Workflow for Parallel Agents

### 9.1 Create isolated worktree

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-agent-worktree.ps1" `
  -TaskName "add-memory-indexing" `
  -AgentName "executor"
```

### 9.2 List active worktrees

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-agent-worktrees.ps1"
```

## 10. Operator Mode and Recovery (Phase 4)

### 10.1 Set operator mode

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-operator-mode.ps1" -Mode interactive
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-operator-mode.ps1" -Mode supervised
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-operator-mode.ps1" -Mode scheduled
```

### 10.2 Open status dashboard

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-operator-status.ps1"
```

Dashboard includes:

1. Active/completed job counts
2. Recent token reduction
3. Recent context load (`memory_context_chars`, `tool_context_chars`)
4. Recent tool calls

Watch mode:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-operator-status.ps1" -Watch
```

### 10.3 Queue tasks (scheduled mode)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\submit-operator-task.ps1" `
  -Task "Create release checklist" `
  -ExecutionMode simulate `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm" `
  -EnableRepair `
  -MaxRepairCycles 2 `
  -Persona conservative
```

### 10.4 Process queue

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\process-operator-queue.ps1" -MaxTasks 3
```

Note:

1. Queue items are converted to deterministic job IDs (`job-<queue_id>`).
2. Queue state is saved before and after each execution for better crash recovery.

### 10.5 Resume interrupted job

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\resume-multi-agent-task.ps1" -JobId "job-YYYYMMDD-HHMMSS"
```

## 11. Connector Ingestion and Pattern Execution (Phase 5)

### 11.1 Register connector

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\register-connector.ps1" `
  -Name "docs-root" `
  -Type filesystem `
  -Source "D:\DnA AI\documentation" `
  -Enabled $true `
  -Tags @("docs","local")
```

### 11.2 Ingest connector data

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\ingest-connector-content.ps1" `
  -ConnectorName "documentation-files" `
  -MaxFiles 12 `
  -MaxCharsPerItem 1800
```

### 11.3 Query ingestion context

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\query-ingestion-context.ps1" `
  -Query "operator mode queue resume" `
  -TopK 5
```

### 11.4 Run Onyx-lite retrieval pipeline

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-onyx-lite-pipeline.ps1" `
  -Task "Create compliance checklist from connector context" `
  -Mode simulate `
  -TopK 3
```

### 11.5 Run OpenHands-lite iterative cycle

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-openhands-lite-cycle.ps1" `
  -Task "Iteratively refine deployment plan" `
  -Iterations 2 `
  -Mode simulate
```

## 12. Event Triggers and Autonomous PR Governance (Phase 6)

### 12.1 Enable event trigger

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\register-event-trigger.ps1" `
  -Name "github-pr-comments" `
  -Provider github `
  -EventTypes @("issue_comment","pull_request_review") `
  -Enabled $true `
  -Route "run-multi-agent-task"
```

### 12.2 Queue and process event payload

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\enqueue-event.ps1" `
  -Provider github `
  -EventType issue_comment `
  -TaskHint "Review PR comment and propose updates" `
  -PayloadJson "{\"repository\":\"DnA_AI\",\"comment\":\"Please improve docs\"}" `
  -SourceId "github#123"

powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\process-event-queue.ps1" `
  -MaxEvents 3 `
  -ExecutionMode simulate `
  -Force
```

### 12.3 Run full org automation cycle

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-org-automation-cycle.ps1" `
  -MaxEvents 3 `
  -MaxTasks 3 `
  -ExecutionMode simulate `
  -Force
```

### 12.4 Validate autonomous PR governance

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\validate-autonomous-pr.ps1" `
  -BranchName "auto/p6-demo" `
  -BaseBranch "main" `
  -Title "P6 automation rollout" `
  -Description "Phase P6 governance and trigger integration." `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")
```

### 12.5 Generate autonomous PR brief

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-autonomous-pr-brief.ps1" `
  -Title "P6 automation rollout" `
  -Summary "Implements Phase P6 event-driven workflow." `
  -Phase "P6" `
  -BranchName "auto/p6-demo" `
  -TriggerSource github `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")
```

## 13. Trading Program Operations (Phase 7)

### 13.1 Generate or import market data

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\import-market-data.ps1" `
  -GenerateSample `
  -Points 320
```

### 13.2 Run backtest and update Gate A

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-backtest.ps1" `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
```

### 13.3 Run full validation suite (Gates A-C)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-validation-suite.ps1"
```

Note: validation suite disables forecast and news integration by default for deterministic gate checks. Use `-DisableForecastForValidation:$false` or `-DisableNewsForValidation:$false` to include merge paths in cycle tests.

### 13.4 Execute single trading cycle

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-cycle.ps1" `
  -Mode demo `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
```

### 13.5 View trading status and gates

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-trading-status.ps1" -LastTrades 10
```

### 13.6 Enable forecast adapter and test providers

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai
```

Optional first-time runtime install:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai -InstallRuntime
```

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-forecast-provider.ps1" `
  -Enabled $true `
  -Provider tirex `
  -FallbackProvider baseline `
  -Mode forecast-priority `
  -MinConfidence 0.45 `
  -Window 96
```

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-forecast-signal.ps1" `
  -Provider tirex `
  -FallbackProvider baseline `
  -AsJson
```

### 13.7 Configure and test news signal adapter

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-news-policy.ps1" `
  -Enabled $true `
  -XEnabled $true `
  -XQuery "(gold OR xauusd OR fomc OR cpi) lang:en -is:retweet" `
  -MinConfidence 0.55 `
  -HighImpactBlackoutMinutes 45
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\add-news-event.ps1" `
  -Title "CPI surprise increases gold volatility" `
  -Source "manual"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-news-signal.ps1" -AsJson
```

### 13.8 Run deterministic cycle with forecast/news disabled

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-cycle.ps1" `
  -Mode sim `
  -DisableForecast `
  -DisableNews
```

### 13.9 Enable MT5 bridge and read live snapshot

```powershell
pip install -r "D:\DnA AI\trading\mt5\requirements.txt"
$env:DNA_MT5_BRIDGE_ENABLED = "1"
$env:DNA_MT5_AUTH = "<mt5_auth>"
```

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-live-trading-snapshot.ps1" `
  -Mode demo `
  -AsJson
```

### 13.10 Watch live PnL and open positions

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\watch-live-pnl.ps1" `
  -Mode demo `
  -IntervalSec 3
```

## 14. Benchmark and Promotion Governance (Phase 8)

### 14.1 Build benchmark evidence

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

For real local-server benchmark evidence (single alias routed across planner/executor/reviewer):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -ExecutionMode local-server `
  -ApiBaseUrl "http://127.0.0.1:8091/v1" `
  -ModelAlias "local-llm" `
  -UseSingleModelAlias `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

### 14.2 Evaluate candidate profile against promotion policy

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-candidate-profile.ps1" `
  -BenchmarkReport "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

### 14.3 Run full quality gate checks (project-wide)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-quality-audit.ps1" `
  -IncludeDashboardSmoke `
  -FailOnIssues `
  -OutputFile "D:\DnA AI\runtime\benchmarks\quality-audit-latest.json"
```

### 14.4 Install local git pre-push quality hook

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-git-quality-hook.ps1" -Force
```

### 14.5 Dashboard regression snapshots and compare flow

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\capture-dashboard-revision.ps1" -RevisionTag "candidate"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\compare-dashboard-revisions.ps1" `
  -BaselineTag "stage-03" `
  -CandidateTag "candidate" `
  -AsJson
```

### 14.6 Evaluate live-trading readiness (Gate D checklist)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1" -AsJson
```

## 15. Health and Troubleshooting

1. Tool not detected:
   - Run `set-agent-env.ps1`, then rerun `find-agent-tools.ps1`.
2. `llama-server` connection errors:
   - Verify server process and endpoint `http://127.0.0.1:8080/v1`.
3. Out-of-memory events:
   - Use smaller model or `-PerformanceProfile balanced` / `cpu-only`.
4. Worktree creation issues:
   - Retry with `-UseNativeGit` in `new-agent-worktree.ps1`.
5. Forecast provider unavailable:
   - Run `run-forecast-signal.ps1 -Provider tirex -FallbackProvider tirex -AsJson` to view runtime error details.
   - Run `install-forecast-models.ps1 -IncludeMoirai` to refresh local forecast model files in `Models\`.
   - If `torch`/`tirex-ts` is missing, keep fallback set to `baseline`.
6. Terminal command rejected:
   - Review `governance\control-center-terminal-policy.json` allow/block regex settings.
   - For token-enabled mode, set env var `DNA_CONTROL_CENTER_TOKEN` and send `X-DNA-Token` header from UI/API calls.

## 16. Runbook Controls

1. Do not modify scripts without updating `DOC-030`.
2. Keep command examples executable as written.
3. Record major operational changes in `DOC-050`.

## 17. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial runbook |
| 1.1.0   | 2026-04-13 | Team   | Added adaptive dynamic profile defaults and profile modes |
| 1.2.0   | 2026-04-13 | Team   | Set NVIDIA-max as default profile and added explicit mode examples |
| 1.3.0   | 2026-04-13 | Team   | Reset default profile to dynamic-max while keeping nvidia-max as optional |
| 1.4.0   | 2026-04-14 | Team   | Added Phase 1 agent toolchain, orchestrator execution, and worktree workflow |
| 1.5.0   | 2026-04-14 | Team   | Added Phase 2 memory operations, skills listing, and token-efficiency measurement |
| 1.6.0   | 2026-04-14 | Team   | Added Phase 3 tool router, browser agent, and tool-log operations |
| 1.7.0   | 2026-04-14 | Team   | Added Phase 4 operator modes, dashboard, queue processing, and resume flow |
| 1.8.0   | 2026-04-14 | Team   | Added Phase 4 dashboard context-load visibility and hardened queue execution metadata |
| 1.9.0   | 2026-04-14 | Team   | Added Phase 5 connector ingestion operations and Onyx/OpenHands-lite execution workflows |
| 1.10.0  | 2026-04-14 | Team   | Added Phase 6 event-trigger operations and autonomous PR governance workflow |
| 1.11.0  | 2026-04-14 | Team   | Added Phase 7 trading-track runbook for MT5 adapter flow, backtests, and gate lifecycle |
| 1.12.0  | 2026-04-14 | Team   | Added Phase 7 forecast adapter operations and provider policy controls |
| 1.13.0  | 2026-04-14 | Team   | Added forecast-model installation operation and local model refresh recovery step |
| 1.14.0  | 2026-04-14 | Team   | Added Phase 8 runbook coverage: neural mesh status, persona controls, news adapter operations, and benchmark/promotion governance flow |
| 1.15.0  | 2026-04-14 | Team   | Added visual dashboard launch operation for live project/runtime monitoring |
| 1.16.0  | 2026-04-14 | Team   | Added control-center launcher operation and documented multi-page settings/mission/terminal endpoints |
| 1.17.0  | 2026-04-14 | Team   | Added multi-tab launcher operation (`-OpenAllTabs`) for opening settings, mission, and terminal pages together |
| 1.18.0  | 2026-04-14 | Team   | Added quality-gate automation operations, dashboard regression capture/compare flow, terminal-policy troubleshooting, and live-trading readiness evaluation runbook steps |
| 1.19.0  | 2026-04-14 | Team   | Added local-server benchmark run pattern with execution-mode and single-model-alias options for readiness evidence generation |
| 1.20.0  | 2026-04-14 | Team   | Updated settings page to Welcome Home project status center with full activate/deactivate runtime controls and new project activation API endpoints |
| 1.21.0  | 2026-04-14 | Team   | Added project terminate runtime API endpoint and dashboard Home terminate action control |
| 1.22.0  | 2026-04-14 | Team   | Added multi-model per-mode launch policies and project launch-activity API/workflow from Home dashboard |
| 1.23.0  | 2026-04-17 | Team   | Added Python control-plane runbook path (`scripts\dna_ai.py`) and launcher guidance for Python-first operations |
| 1.24.0  | 2026-04-17 | Team   | Added multi-server llama.cpp runtime operations (`multi-server start/status/stop`) for concurrent model serving |
| 1.25.0  | 2026-04-21 | Team   | Added X-enabled news sentiment flow, MT5 Python bridge setup, and live PnL/positions monitoring commands |

