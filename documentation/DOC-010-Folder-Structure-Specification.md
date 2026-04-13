# DOC-010: Folder Structure Specification

## 1. Identification

- Document ID: `DOC-010`
- Version: `1.8.0`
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
|   `-- pull_request_template.md
|-- documentation\
|   |-- README.md
|   |-- DOC-001-Document-Control.md
|   |-- DOC-010-Folder-Structure-Specification.md
|   |-- DOC-020-Installation-and-Configuration-llama.cpp.md
|   |-- DOC-030-Operations-Runbook.md
|   |-- DOC-040-Integrations-and-Any-Location-Access.md
|   |-- DOC-050-Change-Management.md
|   |-- DOC-060-Reference-Repository-Evaluation.md
|   `-- DOC-070-Multi-Agent-Platform-Master-Plan.md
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
|   |-- WideSeek-R1-4b.Q5_K_M\
|   |   `-- *.gguf
|   |-- DeepSeek-R1-Q5_K_M\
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
|   |-- memory-api.ps1
|   |-- measure-context-efficiency.ps1
|   |-- set-agent-env.ps1
|   |-- set-llama-env.ps1
|   |-- list-agent-worktrees.ps1
|   |-- new-agent-worktree.ps1
|   `-- start-local-server.ps1
|-- agents\
|   |-- orchestrator\
|   |   |-- README.md
|   |   `-- memory.psm1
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
|       `-- .gitkeep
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
|   `-- patterns\
|       `-- onyx-openhands-patterns.json
|-- automation\
|   |-- README.md
|   `-- triggers\
|       `-- trigger-registry.json
|-- governance\
|   |-- README.md
|   `-- autonomous-pr-policy.json
|-- trading\
|   |-- README.md
|   |-- config\
|   |   `-- risk-policy.json
|   |-- mt5\
|   |   `-- adapter.psm1
|   |-- engine\
|   |   `-- trading-core.psm1
|   |-- strategies\
|   |   `-- xauusd-signal.ps1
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
    |   `-- operator-queue.json (generated at runtime)
    |-- jobs\
    |   `-- .gitkeep
    |-- ingestion\
    |   `-- .gitkeep
    |-- events\
    |   |-- .gitkeep
    |   `-- pr-requests\
    |       `-- .gitkeep
    `-- logs\
        `-- .gitkeep
```

## 5. Structural Rules

1. `documentation\` is mandatory and contains controlled docs only.
2. `llama.cpp\bin\` must contain executable and DLL runtime set.
3. `Models\` must contain model files (`.gguf`) arranged by model folder.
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
20. Root README must always link current document set.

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
