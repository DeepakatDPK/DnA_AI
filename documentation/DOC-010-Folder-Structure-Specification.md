# DOC-010: Folder Structure Specification

## 1. Identification

- Document ID: `DOC-010`
- Version: `1.18.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`

## 2. Purpose

Define the standard and controlled folder structure for the local LLM workspace.

## 3. Root Path

- Project root: `D:\DnA AI`

## 4. Required Structure

```text
D:\DnA AI
|-- Open-llama.cpp-Terminal.cmd
|-- Open llama.cpp Terminal.lnk
|-- README.md
|-- .github\
|   |-- pull_request_template.md
|   `-- workflows\
|       `-- quality-gate.yml
|-- documentation\
|   |-- README.md
|   |-- DOC-001-Document-Control.md
|   |-- DOC-010-Folder-Structure-Specification.md
|   |-- DOC-020-Installation-and-Configuration-llama.cpp.md
|   |-- DOC-030-Operations-Runbook.md
|   |-- DOC-040-Integrations-and-Any-Location-Access.md
|   |-- DOC-050-Change-Management.md
|   |-- DOC-060-Reference-Repository-Evaluation.md
|   |-- DOC-070-Multi-Agent-Platform-Master-Plan.md
|   |-- DOC-080-Full-Potential-Upgrade-Plan.md
|   |-- DOC-090-Project-Status-Report.md
|   |-- DOC-100-Project-Quality-Audit-Report.md
|   |-- DOC-110-Dashboard-Revision-Log.md
|   |-- DOC-120-Scope-and-Capability-Deep-Research-Report.md
|   |-- DOC-130-Live-Trading-Readiness-Checklist.md
|   `-- assets\
|       `-- dashboard-revisions\
|           |-- 2026-04-14-stage-01-settings.png
|           |-- 2026-04-14-stage-02-mission.png
|           `-- 2026-04-14-stage-03-terminal.png
|-- llama.cpp\
|   `-- bin\
|       |-- llama-cli.exe
|       |-- llama-server.exe
|       |-- llama-bench.exe
|       |-- llama-quantize.exe
|       |-- (required ggml/llama DLL files)
|       `-- (other llama.cpp utility executables)
|-- Models\
|   |-- README.md
|   |-- Forecast\
|   |   `-- hf-cache\
|   |-- Moirai-2.0-R-small\
|   |   `-- (model artifacts)
|   |-- Phi-3.5-mini-instruct-Q5_K_M\
|   |   `-- *.gguf
|   |-- Qwen2.5-VL-7B-Instruct-Q5_K_M\
|   |   `-- *.gguf
|   |-- Qwen3-Embedding-0.6B-GGUF\
|   |   `-- *.gguf
|   |-- TiRex\
|   |   `-- (model artifacts)
|   |-- WideSeek-R1-4b.Q5_K_M\
|   |   `-- *.gguf
|   `-- Qwen3-Coder-30B-A3B-Instruct-Q5_K_M\
|       `-- *.gguf
|-- scripts\
|   |-- find-gguf-model.ps1
|   |-- find-agent-tools.ps1
|   |-- list-agent-skills.ps1
|   |-- open-llama-shell.ps1
|   |-- run-local-chat.ps1
|   |-- run-multi-agent-task.ps1
|   |-- invoke-tool-router.ps1
|   |-- run-browser-agent.ps1
|   |-- view-tool-log.ps1
|   |-- set-operator-mode.ps1
|   |-- get-operator-status.ps1
|   |-- resume-multi-agent-task.ps1
|   |-- submit-operator-task.ps1
|   |-- process-operator-queue.ps1
|   |-- run-operator-console.ps1
|   |-- register-connector.ps1
|   |-- list-connectors.ps1
|   |-- ingest-connector-content.ps1
|   |-- query-ingestion-context.ps1
|   |-- list-platform-patterns.ps1
|   |-- run-onyx-lite-pipeline.ps1
|   |-- run-openhands-lite-cycle.ps1
|   |-- register-event-trigger.ps1
|   |-- list-event-triggers.ps1
|   |-- enqueue-event.ps1
|   |-- process-event-queue.ps1
|   |-- run-org-automation-cycle.ps1
|   |-- validate-autonomous-pr.ps1
|   |-- new-autonomous-pr-brief.ps1
|   |-- import-market-data.ps1
|   |-- run-trading-backtest.ps1
|   |-- run-trading-cycle.ps1
|   |-- run-trading-validation-suite.ps1
|   |-- update-trading-gate.ps1
|   |-- get-trading-status.ps1
|   |-- get-live-trading-snapshot.ps1
|   |-- watch-live-pnl.ps1
|   |-- install-forecast-models.ps1
|   |-- run-forecast-signal.ps1
|   |-- set-forecast-provider.ps1
|   |-- run-news-signal.ps1
|   |-- set-news-policy.ps1
|   |-- add-news-event.ps1
|   |-- run-platform-benchmarks.ps1
|   |-- evaluate-candidate-profile.ps1
|   |-- memory-api.ps1
|   |-- set-persona-profile.ps1
|   |-- get-persona-profile.ps1
|   |-- get-neural-mesh-status.ps1
|   |-- measure-context-efficiency.ps1
|   |-- set-agent-env.ps1
|   |-- set-llama-env.ps1
|   |-- list-agent-worktrees.ps1
|   |-- new-agent-worktree.ps1
|   |-- start-local-server.ps1
|   |-- launch-control-center.ps1
|   |-- run-dashboard-smoke.ps1
|   |-- run-quality-audit.ps1
|   |-- install-git-quality-hook.ps1
|   |-- capture-dashboard-revision.ps1
|   |-- compare-dashboard-revisions.ps1
|   |-- evaluate-live-trading-readiness.ps1
|   `-- start-visual-dashboard.ps1
|-- agents\
|   |-- orchestrator\
|   |   |-- README.md
|   |   |-- memory.psm1
|   |   |-- mesh-runtime.psm1
|   |   |-- run-task.ps1
|   |   `-- multi-model-neural-mesh-policy.json
|   |-- skills\
|   |   |-- skills-index.json
|   |   |-- deep-interview-ralplan\
|   |   |   `-- SKILL.md
|   |   |-- memory-curation\
|   |   |   `-- SKILL.md
|   |   |-- parallel-worktree-execution\
|   |   |   `-- SKILL.md
|   |   `-- token-budget-optimizer\
|   |       `-- SKILL.md
|   `-- roles\
|       |-- role-contracts.json
|       |-- planner.md
|       |-- executor.md
|       `-- reviewer.md
|-- memory\
|   |-- README.md
|   |-- short_term\
|   |   `-- .gitkeep
|   `-- long_term\
|       |-- .gitkeep
|       |-- procedural-memory.jsonl (generated at runtime)
|       `-- compression-index.json (generated at runtime)
|-- tools\
|   |-- README.md
|   |-- registry\
|   |   `-- tool-registry.json
|   `-- browser\
|       `-- browser-worker.ps1
|-- connectors\
|   |-- README.md
|   |-- registry\
|   |   `-- connector-registry.json
|   `-- schemas\
|       `-- ingestion-item.schema.json
|-- platform\
|   |-- README.md
|   |-- patterns\
|   |   `-- onyx-openhands-patterns.json
|   `-- dashboard\
|       |-- index.html
|       |-- settings.html
|       |-- mission.html
|       |-- terminal.html
|       |-- styles.css
|       |-- app.js
|       |-- settings.js
|       |-- mission.js
|       `-- terminal.js
|-- automation\
|   |-- README.md
|   `-- triggers\
|       `-- trigger-registry.json
|-- governance\
|   |-- README.md
|   |-- autonomous-pr-policy.json
|   |-- candidate-promotion-policy.json
|   |-- control-center-terminal-policy.json
|   `-- live-trading-readiness-policy.json
|-- trading\
|   |-- README.md
|   |-- config\
|   |   |-- risk-policy.json
|   |   |-- forecast-policy.json
|   |   `-- news-policy.json
|   |-- mt5\
|   |   |-- adapter.psm1
|   |   |-- mt5_bridge.py
|   |   `-- requirements.txt
|   |-- engine\
|   |   `-- trading-core.psm1
|   |-- news\
|   |   `-- news-core.psm1
|   |-- strategies\
|   |   `-- xauusd-signal.ps1
|   |-- forecast\
|   |   |-- README.md
|   |   |-- forecast_adapter.py
|   |   `-- requirements.txt
|   |-- data\
|   |   `-- .gitkeep
|   |-- audit\
|   |   |-- .gitkeep
|   |   `-- backtests\
|   |       `-- .gitkeep
|   `-- gates\
|       `-- gate-status.json
`-- runtime\
    |-- config\
    |   |-- .gitkeep
    |   |-- operator-mode.json (generated at runtime)
    |   |-- operator-queue.json (generated at runtime)
    |   |-- persona-profile.json (generated at runtime)
    |   `-- bridge-registry.json (generated at runtime)
    |-- benchmarks\
    |   `-- .gitkeep
    |-- jobs\
    |   `-- .gitkeep
    |-- ingestion\
    |   `-- .gitkeep
    |-- events\
    |   |-- .gitkeep
    |   `-- pr-requests\
    |       `-- .gitkeep
    `-- logs\
        |-- .gitkeep
        |-- bridge-decisions.jsonl (generated at runtime)
        `-- repair-cycle.jsonl (generated at runtime)
```

## 5. Structural Rules

1. `documentation\` is mandatory and contains controlled docs only.
2. `llama.cpp\bin\` must contain executable and DLL runtime set.
3. `Models\` must contain runtime model artifacts arranged by model folder (`.gguf` for llama.cpp plus forecast-model files as needed).
4. `Models\README.md` must maintain status/capability inventory.
5. `scripts\` must contain operational scripts only.
6. `agents\` contains orchestrator and role contracts.
7. `agents\skills\` contains curated local skill packs and index.
8. `memory\` contains short-term and long-term memory stores.
9. `runtime\jobs`, `runtime\logs`, `runtime\ingestion`, and `runtime\events` are operational output folders.
10. `tools\registry` is the source of truth for tool policy and categories.
11. `runtime\config\operator-mode.json` defines current operator mode.
12. `runtime\config\operator-queue.json` stores scheduled queue items.
13. Runtime-generated `runtime\config\*.json` files are not source-controlled.
14. `connectors\registry\connector-registry.json` is the source of truth for connector onboarding.
15. `platform\patterns\onyx-openhands-patterns.json` defines local lightweight expansion patterns.
16. `automation\triggers\trigger-registry.json` defines optional Slack/Linear/GitHub event trigger paths.
17. `governance\autonomous-pr-policy.json` is the source of truth for autonomous PR controls.
18. `trading\` contains MT5 adapter abstractions, signal/risk logic, and gate controls.
19. Runtime trading market data and audit artifacts are not source-controlled (`trading\data\*.csv`, `trading\audit\*`).
20. `trading\config\forecast-policy.json` governs forecast provider selection and signal-merge behavior.
21. `trading\config\news-policy.json` governs news-signal scoring, X/RSS feed ingestion settings, and blackout/veto behavior.
22. `governance\candidate-promotion-policy.json` governs benchmark-based candidate promotion decisions.
23. Root README must always link current document set.
24. `agents\orchestrator\multi-model-neural-mesh-policy.json` defines role-model mapping, bridge adaptation controls, and bounded self-repair/evolution settings.
25. `.github\workflows\quality-gate.yml` defines CI-level quality checks for push and PR validation.
26. `governance\control-center-terminal-policy.json` governs `/api/terminal` command safety policy.
27. `governance\live-trading-readiness-policy.json` governs Gate-D unlock readiness thresholds.

## 6. Naming Conventions

- Directories: `PascalCase` or product name with symbols preserved from upstream model naming.
- Docs: `DOC-XXX-Descriptive-Name.md`
- Scripts: `verb-object.ps1`

## 7. Conformance Check

A project state is considered conformant when:

- All required folders exist.
- At least one runnable `.gguf` model is present.
- `llama-cli.exe` and `llama-server.exe` are available in `llama.cpp\bin`.
- All referenced docs exist and are internally consistent.

## 8. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial folder structure specification |
| 1.1.0   | 2026-04-14 | Team   | Added Phase 1 multi-agent folders, scripts, and runtime directories |
| 1.2.0   | 2026-04-14 | Team   | Added Phase 2 memory layer, skill packs, and efficiency measurement scripts |
| 1.3.0   | 2026-04-14 | Team   | Added Phase 3 tooling layer, browser worker, and router scripts |
| 1.4.0   | 2026-04-14 | Team   | Added Phase 4 operator mode, queue, and recovery/resume scripts |
| 1.5.0   | 2026-04-14 | Team   | Marked runtime config JSON artifacts as generated outputs and clarified source-control boundaries |
| 1.6.0   | 2026-04-14 | Team   | Added Phase 5 connector registry, ingestion runtime, and Onyx/OpenHands-lite pattern assets |
| 1.7.0   | 2026-04-14 | Team   | Added Phase 6 event automation, PR governance policy assets, and runtime event paths |
| 1.8.0   | 2026-04-14 | Team   | Added Phase 7 trading track modules, scripts, and gate-control assets |
| 1.9.0   | 2026-04-14 | Team   | Added Phase 7 forecast adapter layer (baseline, TiRex, Moirai hook) and forecast policy scripts |
| 1.10.0  | 2026-04-14 | Team   | Added forecast model installation script and related asset paths |
| 1.11.0  | 2026-04-14 | Team   | Added neural-mesh orchestrator policy file and updated model-folder inventory to current local setup |
| 1.12.0  | 2026-04-14 | Team   | Added DOC-080 full-potential upgrade roadmap to controlled documentation structure |
| 1.13.0  | 2026-04-14 | Team   | Added Phase 8 structure coverage for mesh-runtime module, persona/news/benchmark scripts, candidate-promotion policy, and runtime bridge/repair artifacts |
| 1.14.0  | 2026-04-14 | Team   | Added DOC-090 project status report to controlled documentation structure |
| 1.15.0  | 2026-04-14 | Team   | Added visual dashboard interface assets and local dashboard server script |
| 1.16.0  | 2026-04-14 | Team   | Expanded control-center structure to multi-page settings/mission/terminal UI and added launcher script |
| 1.17.0  | 2026-04-14 | Team   | Added quality/scope/dashboard-revision documentation set and dashboard screenshot asset paths |
| 1.18.0  | 2026-04-14 | Team   | Added quality-gate workflow/scripts, terminal security policy file, live-trading readiness policy/script, and DOC-130 checklist |
| 1.19.0  | 2026-04-21 | Team   | Added MT5 Python bridge files and live trading snapshot/watch scripts; expanded news policy structure for X ingestion |
