# DnA AI Local LLM Workspace

This repository is configured for running local LLMs with `llama.cpp` on Windows.

Default runtime mode is now `dynamic-max` (adaptive GPU + CPU + RAM).
Primary control-plane entrypoint is now Python: `scripts\dna_ai.py`.

## Project Scope

- Host GGUF models in `Models\`
- Run local chat and API serving with `llama.cpp`
- Maintain operational documentation in ISO-style controlled documents

## Quick Links

- Main docs index: `documentation\README.md`
- Folder structure specification: `documentation\DOC-010-Folder-Structure-Specification.md`
- llama.cpp installation and configuration: `documentation\DOC-020-Installation-and-Configuration-llama.cpp.md`
- Operations runbook: `documentation\DOC-030-Operations-Runbook.md`
- Any-location access and integration: `documentation\DOC-040-Integrations-and-Any-Location-Access.md`
- Change and documentation policy: `documentation\DOC-050-Change-Management.md`
- Reference repo evaluation and adoption plan: `documentation\DOC-060-Reference-Repository-Evaluation.md`
- Multi-agent master implementation plan: `documentation\DOC-070-Multi-Agent-Platform-Master-Plan.md`
- Full-potential upgrade roadmap: `documentation\DOC-080-Full-Potential-Upgrade-Plan.md`
- Current project status report: `documentation\DOC-090-Project-Status-Report.md`
- Project quality audit report: `documentation\DOC-100-Project-Quality-Audit-Report.md`
- Dashboard revision log with images: `documentation\DOC-110-Dashboard-Revision-Log.md`
- Scope and capability deep research report: `documentation\DOC-120-Scope-and-Capability-Deep-Research-Report.md`
- Live-trading readiness checklist: `documentation\DOC-130-Live-Trading-Readiness-Checklist.md`
- Python control-plane improvement analysis: `documentation\DOC-140-Python-Control-Plane-Improvement-Analysis.md`

## Current Runtime Paths

- Project root: `D:\DnA AI`
- llama.cpp binaries: `D:\DnA AI\llama.cpp\bin`
- Models root: `D:\DnA AI\Models`
- Models registry: `D:\DnA AI\Models\README.md`
- Scripts: `D:\DnA AI\scripts`

## Operational Scripts

- `scripts\dna_ai.py` (Python control plane: native runtime + PowerShell compatibility bridge)
- `scripts\find-gguf-model.ps1`
- `scripts\set-llama-env.ps1`
- `scripts\run-local-chat.ps1`
- `scripts\start-local-server.ps1`
- `scripts\open-llama-shell.ps1`
- `scripts\set-agent-env.ps1`
- `scripts\find-agent-tools.ps1`
- `scripts\run-multi-agent-task.ps1`
- `scripts\new-agent-worktree.ps1`
- `scripts\list-agent-worktrees.ps1`
- `scripts\memory-api.ps1`
- `scripts\set-persona-profile.ps1`
- `scripts\get-persona-profile.ps1`
- `scripts\get-neural-mesh-status.ps1`
- `scripts\list-agent-skills.ps1`
- `scripts\measure-context-efficiency.ps1`
- `scripts\invoke-tool-router.ps1`
- `scripts\run-browser-agent.ps1`
- `scripts\start-visual-dashboard.ps1`
- `scripts\launch-control-center.ps1`
- `scripts\activate-project-and-launch-dashboard.ps1`
- `scripts\run-dashboard-smoke.ps1`
- `scripts\run-quality-audit.ps1`
- `scripts\install-git-quality-hook.ps1`
- `scripts\capture-dashboard-revision.ps1`
- `scripts\compare-dashboard-revisions.ps1`
- `scripts\evaluate-live-trading-readiness.ps1`
- `scripts\view-tool-log.ps1`
- `scripts\set-operator-mode.ps1`
- `scripts\get-operator-status.ps1`
- `scripts\submit-operator-task.ps1`
- `scripts\process-operator-queue.ps1`
- `scripts\resume-multi-agent-task.ps1`
- `scripts\run-operator-console.ps1`
- `scripts\register-connector.ps1`
- `scripts\list-connectors.ps1`
- `scripts\ingest-connector-content.ps1`
- `scripts\query-ingestion-context.ps1`
- `scripts\list-platform-patterns.ps1`
- `scripts\run-onyx-lite-pipeline.ps1`
- `scripts\run-openhands-lite-cycle.ps1`
- `scripts\register-event-trigger.ps1`
- `scripts\list-event-triggers.ps1`
- `scripts\enqueue-event.ps1`
- `scripts\process-event-queue.ps1`
- `scripts\run-org-automation-cycle.ps1`
- `scripts\validate-autonomous-pr.ps1`
- `scripts\new-autonomous-pr-brief.ps1`
- `scripts\import-market-data.ps1`
- `scripts\run-trading-backtest.ps1`
- `scripts\run-trading-cycle.ps1`
- `scripts\run-trading-validation-suite.ps1`
- `scripts\run-news-signal.ps1`
- `scripts\set-news-policy.ps1`
- `scripts\add-news-event.ps1`
- `scripts\update-trading-gate.ps1`
- `scripts\get-trading-status.ps1`
- `scripts\install-forecast-models.ps1`
- `scripts\run-forecast-signal.ps1`
- `scripts\set-forecast-provider.ps1`
- `scripts\run-platform-benchmarks.ps1`
- `scripts\run-local-benchmark-oneclick.ps1`
- `scripts\evaluate-candidate-profile.ps1`
- `Open-llama.cpp-Terminal.cmd`
- `Open-DnA-Python-Control.cmd`
- `Open llama.cpp Terminal.lnk` (double-click launcher)
- `Run-Local-Benchmark-OneClick.cmd` (double-click benchmark + readiness)

## Startup (Fast Path)

```powershell
python "D:\DnA AI\scripts\dna_ai.py" env-llama --project-root "D:\DnA AI"
python "D:\DnA AI\scripts\dna_ai.py" models --project-root "D:\DnA AI" --numbered
python "D:\DnA AI\scripts\dna_ai.py" chat --project-root "D:\DnA AI"
```

To run server:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" server --project-root "D:\DnA AI"
```

To run multiple llama.cpp model servers together:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server start `
  --project-root "D:\DnA AI" `
  --model "Qwen3-Coder-30B-A3B-Instruct-Q5_K_M" `
  --model "WideSeek-R1-4b.Q5_K_M" `
  --base-port 8161 `
  --performance-profile dynamic-max

python "D:\DnA AI\scripts\dna_ai.py" multi-server status --project-root "D:\DnA AI"
python "D:\DnA AI\scripts\dna_ai.py" multi-server stop --project-root "D:\DnA AI"
```

Auto-select enabled models from runtime settings:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" multi-server start `
  --project-root "D:\DnA AI" `
  --from-settings `
  --max-models 3 `
  --base-port 8161
```

Performance profile options:

- `dynamic-max` (default): adaptive GPU + CPU + RAM
- `nvidia-max`: force max NVIDIA usage (`Vulkan1`, `-ngl all`)
- `balanced`: lower memory pressure
- `cpu-only`: force CPU mode

## One-Click Numbered Launch

Double-click:

- `D:\DnA AI\Open-DnA-Python-Control.cmd`

The launcher now shows numbered model options (`[1]`, `[2]`, `[3]`).

- Enter a number to launch that model immediately.
- Sharded/incomplete models are marked `Downloading` and blocked until complete.

## One-Click Project Activate + Dashboard

Double-click:

- `D:\DnA AI\Open-llama.cpp-Terminal.cmd`

This now does all of these in one click:

- activates llama environment (`set-llama-env.ps1`)
- activates agent tool environment (`set-agent-env.ps1`)
- launches control center dashboard (`settings`, `mission`, `terminal` tabs)
- uses Python control-plane entrypoint (`scripts\dna_ai.py`) for orchestration

## One-Click Benchmark + Readiness

Double-click:

- `D:\DnA AI\Run-Local-Benchmark-OneClick.cmd`

This one-click flow will:

- start local `llama-server` if not already running
- run benchmark in `local-server` mode with single model alias routing
- run live-trading readiness evaluation and save latest report

## Multi-Agent Phase 1

Toolchain detection:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-agent-env.ps1"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\find-agent-tools.ps1"
```

Run planner/executor/reviewer pipeline:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Create a safe implementation plan for feature X" `
  -Mode simulate
```

Run with bounded self-repair and explicit persona:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Harden queue processing and recovery behavior" `
  -Mode simulate `
  -EnableRepair `
  -MaxRepairCycles 3 `
  -Persona balanced
```

Check bridge and repair runtime status:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-neural-mesh-status.ps1"
```

Create isolated agent worktree:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-agent-worktree.ps1" `
  -TaskName "implement-feature-x" `
  -AgentName "executor"
```

Neural multi-model policy file:

- `D:\DnA AI\agents\orchestrator\multi-model-neural-mesh-policy.json`
- Defines planner/coder/helper/reviewer-veto model mapping and self-evolution/self-repair limits.

## Memory and Skills (Phase 2)

Memory stats and search:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action stats
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action search -Query "phase planning"
```

Run memory maintenance and promote repeated patterns into procedural memory:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action maintain
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\memory-api.ps1" -Action promote
```

List active local skills:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-agent-skills.ps1"
```

Measure token/context efficiency:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\measure-context-efficiency.ps1" -RecentJobs 5
```

## Tool Router and Browser (Phase 3)

Invoke a policy-checked tool:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\invoke-tool-router.ps1" `
  -ToolName "browser.search" `
  -TaskId "phase3-check" `
  -JsonPayload "{\"query\":\"multi agent policy router\",\"top_k\":3}"
```

Run browser agent:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-browser-agent.ps1" `
  -Query "local browser worker ai orchestration"
```

`run-browser-agent.ps1` now returns `structured_evidence` with extracted facts, risk flags, and confidence.

Start visual dashboard:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-visual-dashboard.ps1" `
  -Port 8090 `
  -OpenBrowser
```

Control-center pages:

- `http://127.0.0.1:8090/settings.html` (Welcome Home: project status + full activate/deactivate + model routing)
- `http://127.0.0.1:8090/mission.html` (live mission and interconnection view)
- `http://127.0.0.1:8090/terminal.html` (interactive command terminal)
- `http://127.0.0.1:8090/api/project/activate` (POST activate full project runtime)
- `http://127.0.0.1:8090/api/project/launch-activity` (POST launch selected activity profile/runtime)
- `http://127.0.0.1:8090/api/project/deactivate` (POST deactivate full project runtime)
- `http://127.0.0.1:8090/api/project/terminate` (POST terminate runtime + disable model toggles)

Project Modes now run with profile-specific launch policies (different purposes and max live model count per mode). Use `Launch Activity` in the Home page Project Modes panel to start the selected activity profile directly.

One-click launcher (recommended):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\launch-control-center.ps1" `
  -ProjectRoot "D:\DnA AI" `
  -Port 8090
```

Open all dashboard pages in browser tabs:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\launch-control-center.ps1" `
  -ProjectRoot "D:\DnA AI" `
  -Port 8090 `
  -OpenAllTabs
```

Or double-click:

- `D:\DnA AI\Open llama.cpp Terminal.lnk`
- `D:\DnA AI\Open-llama.cpp-Terminal.cmd` (project activation + dashboard launch)
- Terminal command policy: `D:\DnA AI\governance\control-center-terminal-policy.json`

View tool call logs:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\view-tool-log.ps1" -Last 20
```

Run quality audit + dashboard smoke:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-quality-audit.ps1" `
  -IncludeDashboardSmoke `
  -FailOnIssues
```

Install local git pre-push quality hook:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-git-quality-hook.ps1" -Force
```

Capture/compare dashboard revisions:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\capture-dashboard-revision.ps1" -RevisionTag "r1"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\compare-dashboard-revisions.ps1" `
  -BaselineTag "stage-03" `
  -CandidateTag "r1" `
  -AsJson
```

## Operator Mode (Phase 4)

Set mode:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-operator-mode.ps1" -Mode interactive
```

Dashboard:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-operator-status.ps1"
```

The dashboard shows job counts, token reduction, context-load metrics, and recent tool calls.

Queue and process tasks (scheduled mode):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\submit-operator-task.ps1" `
  -Task "Create architecture review" `
  -ExecutionMode simulate `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\process-operator-queue.ps1" -MaxTasks 3
```

Set or inspect active persona profile:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-persona-profile.ps1" -Persona conservative
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-persona-profile.ps1"
```

Resume interrupted job:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\resume-multi-agent-task.ps1" -JobId "job-YYYYMMDD-HHMMSS"
```

## Platform Expansion (Phase 5)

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

Ingest and query:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\ingest-connector-content.ps1" `
  -ConnectorName "documentation-files" `
  -MaxFiles 12 `
  -MaxCharsPerItem 1800
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\query-ingestion-context.ps1" `
  -Query "operator mode queue resume" `
  -TopK 5
```

Run lite expansion patterns:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-onyx-lite-pipeline.ps1" `
  -Task "Build checklist from connector context" `
  -Mode simulate
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-openhands-lite-cycle.ps1" `
  -Task "Iteratively refine deployment checklist" `
  -Iterations 2 `
  -Mode simulate
```

## Org Automation Extensions (Phase 6)

Enable and inspect event triggers:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\register-event-trigger.ps1" `
  -Name "github-pr-comments" `
  -Provider github `
  -EventTypes @("issue_comment","pull_request_review") `
  -Enabled $true
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\list-event-triggers.ps1"
```

Queue/process events:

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

Govern autonomous PR flow:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\validate-autonomous-pr.ps1" `
  -BranchName "auto/p6-demo" `
  -BaseBranch "main" `
  -Title "P6 automation rollout" `
  -Description "Phase P6 governance and trigger integration." `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")

powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\new-autonomous-pr-brief.ps1" `
  -Title "P6 automation rollout" `
  -Summary "Phase P6 event-driven workflow." `
  -Phase "P6" `
  -BranchName "auto/p6-demo" `
  -TriggerSource github `
  -ChangedFiles @("documentation/DOC-050-Change-Management.md","scripts/process-event-queue.ps1")
```

## Trading Program (Phase 7)

Generate market data, run backtest, and update Gate A:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\import-market-data.ps1" `
  -GenerateSample `
  -Points 320
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-backtest.ps1" `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
```

Run full validation suite (advances Gates A-C):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-validation-suite.ps1"
```

Validation suite uses deterministic trading signal mode by default (`-DisableForecastForValidation`).

Run one cycle and inspect status:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-cycle.ps1" `
  -Mode demo `
  -DataFile "D:\DnA AI\trading\data\XAUUSD_market.csv" `
  -UpdateGate
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-trading-status.ps1" -LastTrades 10
```

Enable and test news signal adapter:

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

Set X API bearer token (session scope) before running X-enabled news fetch:

```powershell
$env:DNA_X_BEARER_TOKEN = "<x_api_bearer_token>"
```

Run trading cycle without forecast/news (deterministic validation mode):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-trading-cycle.ps1" `
  -Mode sim `
  -DisableForecast `
  -DisableNews
```

Enable MT5 Python bridge and monitor live PnL/positions:

```powershell
pip install -r "D:\DnA AI\trading\mt5\requirements.txt"
$env:DNA_MT5_BRIDGE_ENABLED = "1"
$env:DNA_MT5_AUTH = "<mt5_auth>"

powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-live-trading-snapshot.ps1" `
  -Mode demo `
  -AsJson

powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\watch-live-pnl.ps1" `
  -Mode demo `
  -IntervalSec 3
```

Enable forecasting provider (TiRex with baseline fallback):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-forecast-provider.ps1" `
  -Enabled $true `
  -Provider tirex `
  -FallbackProvider baseline `
  -Mode forecast-priority `
  -MinConfidence 0.45 `
  -Window 96
```

Install or refresh forecast model assets under `Models\`:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai
```

First-time setup can include runtime dependencies:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\install-forecast-models.ps1" -IncludeMoirai -InstallRuntime
```

Check forecast output:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-forecast-signal.ps1" `
  -Provider tirex `
  -FallbackProvider baseline `
  -AsJson
```

## Benchmark and Promotion Governance

Run platform benchmark set and evaluate promotion eligibility:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-candidate-profile.ps1" `
  -BenchmarkReport "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

Build benchmark evidence against a running local `llama-server` endpoint (single local model alias for all roles):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-platform-benchmarks.ps1" `
  -SampleTasks 5 `
  -ExecutionMode local-server `
  -ApiBaseUrl "http://127.0.0.1:8091/v1" `
  -ModelAlias "local-llm" `
  -UseSingleModelAlias `
  -OutputFile "D:\DnA AI\runtime\benchmarks\benchmark-latest.json"
```

Live-trading readiness evaluation (Gate D checklist):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1" -AsJson
```

