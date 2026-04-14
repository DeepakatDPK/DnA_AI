# DOC-070: Multi-Agent Platform Master Plan

## 1. Identification

- Document ID: `DOC-070`
- Version: `1.12.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`

## 2. Purpose

Define the detailed implementation plan for `DnA AI` to build a local-first multi-agent platform that can:

1. Read/write project files autonomously
2. Use tools and browser workflows automatically
3. Preserve memory with low-token operation
4. Coordinate multiple agents and roles
5. Evolve prompts/skills based on outcomes
6. Support an interactive AI operator experience
7. Add a safety-gated autonomous `XAUUSD` trading subsystem on `MT5`

## 3. Scope

In scope:

1. Local model runtime and routing
2. Multi-agent orchestration
3. Memory and retrieval layers
4. Tool and browser automation
5. Self-improvement control loop
6. Human-in-the-loop and autonomous execution modes
7. Trading subsystem architecture and risk controls

Out of scope for v1:

1. Fully unattended live trading without risk gates
2. Cloud-only mandatory dependencies
3. Unbounded tool execution without policy controls

## 4. Design Principles

1. Local-first execution, cloud optional.
2. Safety by default: least privilege, explicit policy gates.
3. Token frugality by architecture, not prompt tricks only.
4. Deterministic workflows around probabilistic agents.
5. Full traceability of actions, prompts, tools, and decisions.
6. Incremental rollout with measurable acceptance criteria.

## 5. Target Capabilities and Acceptance Criteria

### 5.1 Agent Platform

1. At least 4 concurrent agents with isolated workspaces.
2. Automatic tool selection from a controlled registry.
3. Automatic web research in a sandboxed browser path.
4. Multi-step task completion without manual prompt chaining.

### 5.2 Memory and Token Efficiency

1. Persistent memory store survives restarts.
2. Context windows receive only retrieved relevant snippets.
3. Average token usage reduced at least 40% vs naive full-context baseline.

### 5.3 Reliability and Safety

1. Every tool call is logged with input/output metadata.
2. Critical tools require policy checks before execution.
3. All autonomous jobs are resumable after process interruption.

### 5.4 Trading Track

1. Strategy decisions and risk decisions split into separate agents.
2. Demo-forward release: paper/demo first, then live gated approval.
3. Hard stop mechanisms: max drawdown, max daily loss, max position size.

## 6. Reference-to-Capability Utilization Plan

| Reference Repo | Planned Use in DnA AI | Phase |
|---|---|---|
| `01_anomalyco__opencode` | Local coding-agent runtime option and terminal UX patterns | P1 |
| `02_openai__codex` | Primary coding agent and execution baseline | Active |
| `03_OpenHands__OpenHands` | Long-term SDK patterns for large-scale agent workflows | P5 |
| `04_cline__cline` | IDE integration patterns for future VS Code mode | P4 |
| `05_block__goose` | Extensible local agent architecture reference | P5 |
| `06_Kilo-Org__kilocode` | IDE agent workflow ideas and SDK patterns | P5 |
| `07_Aider-AI__aider` | Secondary coding agent for local model workflows | P1 |
| `08_langchain-ai__open-swe` | Org-level orchestration patterns (Slack/Linear/GitHub) | P6 |
| `09_ultraworkers__claw-code-parity` | Experimental harness concepts only | Deferred |
| `10_ultraworkers__claw-code` | Experimental harness concepts only | Deferred |
| `11_Yeachan-Heo__oh-my-codex` | Workflow scaffolding and role/skill activation structure | P2 |
| `12_EveryInc__compound-engineering-plugin` | Plugin packaging and marketplace structure reference | P4 |
| `13_anthropics__claude-plugins-official` | Plugin governance and trust model reference | P3 |
| `14_thedotmack__claude-mem` | Persistent memory and compression strategy | P2 |
| `15_wshobson__agents` | Multi-agent orchestration taxonomy and plugin decomposition | P3 |
| `16_alirezarezvani__claude-skills` | Reusable skill library and cross-tool skill conversion | P2 |
| `17_njbrake__agent-of-empires` | Session-manager patterns (Linux-first, reference only) | P5 |
| `18_smtg-ai__claude-squad` | Multi-session manager model for concurrent agents | P3 |
| `19_max-sixty__worktrunk` | Worktree isolation for parallel agent tasks | P1 |
| `20_jarrodwatts__claude-hud` | Operator HUD for context/tools/task visibility | P4 |
| `21_openclaw__openclaw` | Interactive assistant and channel integration ideas | P6 |
| `22_elder-plinius__G0DM0D3` | Multi-model UI and sandbox interface ideas | P6 |
| `23_onyx-dot-app__onyx` | Local RAG/app-layer and connector strategy | P5 |
| `24_msitarzewski__agency-agents` | Persona library and role prompts | P2 |
| `25_666ghj__MiroFish` | Scenario simulation concepts for strategy backtesting | P7 |
| `26_lightpanda-io__browser` | Lightweight browser automation engine | P3 |
| `27_affaan-m__everything-claude-code` | Harness optimization and process playbook | P2 |
| `28_shareAI-lab__learn-claude-code` | Systematic harness engineering practices | P2 |
| `29_TauricResearch__TradingAgents` | Trading multi-agent decomposition and backtest patterns | P7 |
| `30_cloudcommunity__Free-Certifications` | Team upskilling path | Continuous |

## 7. Target Architecture

### 7.1 Core Layers

1. `Inference Layer`: `llama.cpp` with profile-based model routing.
2. `Orchestration Layer`: planner, executor, reviewer, tool-agent, memory-agent.
3. `Memory Layer`: short-term rolling summary + long-term vector/relational store.
4. `Tool Layer`: policy-checked registry for file/git/shell/http/browser actions.
5. `Interaction Layer`: terminal-first UI, later dashboard/HUD.
6. `Governance Layer`: audit logs, policy checks, risk controls.

### 7.2 Planned Agent Roles

1. `Chief Planner Agent`
2. `Code Executor Agent`
3. `Verification Agent`
4. `Memory Curator Agent`
5. `Research/Browser Agent`
6. `Tool Router Agent`
7. `Trading Signal Agent` (trading track)
8. `Risk Agent` (trading track)
9. `Execution Agent` (trading track)
10. `Audit/Compliance Agent` (trading track)

### 7.3 Approved Multi-Model Role Setup (Current Target)

1. `Strategic Planner` -> `Qwen3-Coder-30B-A3B-Instruct-Q5_K_M`
2. `Code Executor` -> `Qwen3-Coder-30B-A3B-Instruct-Q5_K_M`
3. `Fast Helper / Triage` -> `Phi-3.5-mini-instruct-Q5_K_M`
4. `Review + Veto` -> `WideSeek-R1-4b.Q5_K_M` with deterministic policy gates as final authority
5. `Visual Analyst` -> `Qwen2.5-VL-7B-Instruct-Q5_K_M` (on-demand only)
6. `Memory Embedder` -> `Qwen3-Embedding-0.6B-GGUF`
7. `Forecast Primary` -> `TiRex`
8. `Forecast Fallback` -> `baseline`
9. `Forecast Experimental` -> `Moirai-2.0-R-small` (research mode)

### 7.4 Neural-Bridge Mesh Interconnect (Self-Extending)

The multi-model system connects roles through a weighted bridge mesh, not fixed one-way chains.

1. Each role emits structured messages: `intent`, `confidence`, `risk_flags`, `context_hash`, `artifact_refs`.
2. A bridge is a reusable routing edge from one role to another keyed by task pattern and evidence type.
3. Bridge weights increase when downstream outcomes pass quality and safety checks.
4. Bridge weights decay over time when unused or when they produce regressions.
5. New bridges are created automatically when a novel task pattern appears and no existing bridge meets confidence threshold.
6. Bridge promotion to persistent memory requires minimum success-rate and minimum sample-count.
7. Veto path is always hard-wired to governance gates; no adaptive bridge can bypass deterministic veto rules.

## 8. Planned Folder and Module Layout

Planned additions under `D:\DnA AI`:

1. `agents\orchestrator\`
2. `agents\orchestrator\multi-model-neural-mesh-policy.json`
3. `agents\roles\`
4. `agents\skills\`
5. `memory\short_term\`
6. `memory\long_term\`
7. `tools\registry\`
8. `tools\browser\`
9. `runtime\jobs\`
10. `runtime\logs\`
11. `trading\mt5\`
12. `trading\risk\`
13. `trading\backtests\`

## 9. Token-Efficiency Strategy

1. Retrieval-first context assembly.
2. Mandatory task summarization at phase boundaries.
3. Strict role prompts with compact schemas.
4. Tool outputs compressed before memory persistence.
5. Prompt cache keys by task signature and repo state.
6. Small model for routing/summarization, larger model only for hard reasoning.

## 10. Memory Architecture

1. `Working Memory`: active task state and short summaries.
2. `Episodic Memory`: completed task outcomes and lessons.
3. `Procedural Memory`: reusable playbooks, skills, and tool recipes.
4. `Semantic Memory`: vectorized knowledge chunks and repository facts.

Memory lifecycle:

1. Capture
2. Normalize
3. Score relevance/quality
4. Store
5. Retrieve by intent
6. Re-compress over time

## 11. Tooling and Autonomous Browser Design

1. Tool registry with categories: filesystem, shell, git, web, mt5.
2. Policy tiers: `allow`, `allow-with-guard`, `deny`.
3. Browser path: `lightpanda` primary, Playwright fallback.
4. Browser agent returns structured extraction objects, not raw page dumps.
5. Tool-call budgets per task to prevent runaway loops.

## 12. Self-Evolution Loop

1. Task run produces structured telemetry.
2. Evaluator scores quality, safety, cost, latency.
3. Candidate improvements generated for prompts/skills/routing rules.
4. Candidates tested in sandbox tasks.
5. Only higher-scoring candidates promoted to active profile.

Promotion policy:

1. Must improve quality score.
2. Must not degrade safety checks.
3. Must meet token budget threshold.

### 12.1 Self-Repair Control Loop

1. Every failed or low-quality task enters a bounded repair loop.
2. Repair loop sequence: `diagnose -> patch -> validate -> review -> decide`.
3. Maximum repair cycles per task are capped.
4. Auto-rollback is required when validation fails after patch.
5. Repeated failure patterns are converted into procedural memory and future pre-check gates.
6. Veto role can block repeated risky retries even when planner confidence is high.

### 12.2 Default Settings Baseline

1. Self-evolution: `enabled`.
2. Self-repair: `enabled`.
3. Max repair cycles: `3`.
4. Candidate promotion window: `20` tasks.
5. Minimum bridge promotion success rate: `0.67`.
6. Bridge decay half-life: `24` hours.
7. Safety violation budget for promotion: `0`.
8. Veto source of truth: deterministic policy gates, then reviewer signal.

## 13. MT5 XAUUSD Autonomous Trading Track

### 13.1 Architecture

1. `Market Data Agent`: ingests candles, spreads, session context, economic events.
2. `Signal Agent`: creates directional hypotheses.
3. `Risk Agent`: enforces limits and position sizing.
4. `Execution Agent`: sends MT5 orders only if risk checks pass.
5. `Audit Agent`: logs rationale and post-trade analytics.

### 13.2 Mandatory Safety Gates

1. `Gate A`: historical backtest pass.
2. `Gate B`: forward paper trading pass.
3. `Gate C`: MT5 demo account pass.
4. `Gate D`: limited live mode with reduced notional and hard kill switch.

### 13.3 Risk Policy Baseline

1. Max risk per trade cap.
2. Max daily loss cap.
3. Max weekly drawdown cap.
4. Trading pause after N consecutive losses.
5. Automatic flatten on platform disconnect anomalies.

## 14. Phase-by-Phase Execution Plan

### P0: Baseline Stabilization (Done/Verify)

1. Confirm local `llama.cpp` runtime stability.
2. Freeze model registry and startup scripts.
3. Lock documentation controls.

Deliverable:

1. Stable local chat/server baseline with documented runbook.

### P1: Foundation Build (Weeks 1-2) - Completed on 2026-04-14

1. Install/adopt `worktrunk`, `aider`, `opencode`.
2. Create orchestrator skeleton and role contracts.
3. Set up isolated worktree workflow for parallel agents.

Deliverable:

1. Multi-agent task can run with planner/executor/reviewer roles.

Completion evidence:

1. `scripts\set-agent-env.ps1` and `scripts\find-agent-tools.ps1` added and validated.
2. `agents\orchestrator\run-task.ps1` plus role contracts added and validated in simulated mode.
3. `scripts\new-agent-worktree.ps1` and `scripts\list-agent-worktrees.ps1` validated with both native git and worktrunk path.

### P2: Memory and Skills (Weeks 3-4) - Completed on 2026-04-14

1. Implement memory stores and retrieval APIs.
2. Integrate selected skills from reference libraries.
3. Add prompt compression and summary checkpoints.

Deliverable:

1. Persistent memory with measurable token reduction.

Completion evidence:

1. Memory module implemented: `agents\orchestrator\memory.psm1`.
2. Memory APIs implemented: `scripts\memory-api.ps1` with `add/search/recent/stats`.
3. Skill packs integrated in `agents\skills\` with catalog in `skills-index.json`.
4. Orchestrator now writes summary checkpoints and `token-metrics.json`.
5. Validation run produced `52.81%` context/token reduction on measured job.

### P3: Tool Router and Browser Agent (Weeks 5-6) - Completed on 2026-04-14

1. Implement tool registry and policy engine.
2. Integrate autonomous browser worker (`lightpanda` path).
3. Add operator logs for every tool call.

Deliverable:

1. Agents autonomously call tools/browser with auditable traces.

Completion evidence:

1. Tool registry implemented: `tools\registry\tool-registry.json`.
2. Policy router implemented: `scripts\invoke-tool-router.ps1` with guard/deny logic.
3. Browser worker implemented: `tools\browser\browser-worker.ps1` and `scripts\run-browser-agent.ps1`.
4. Tool logs and budgets implemented:
   - `runtime\logs\tool-calls.jsonl`
   - `runtime\logs\tool-budget.json`
5. Orchestrator automatically calls browser tools and injects tool observations into prompts.

### P4: Interactive AI Operator Mode (Weeks 7-8) - Completed on 2026-04-14

1. Add operator dashboard/HUD for active jobs and context load.
2. Add mode switching: interactive, supervised autonomous, scheduled.
3. Add recovery and resume flows.

Deliverable:

1. Interactive AI control surface for daily operations.

### P5: Platform Expansion (Weeks 9-10) - Completed on 2026-04-14

1. Pilot `Onyx`/`OpenHands` patterns where justified.
2. Add connector-ready ingestion path for future enterprise integrations.

Deliverable:

1. Extended platform capabilities with controlled complexity.

### P6: Org Automation Extensions (Weeks 11-12) - Completed on 2026-04-14

1. Add optional Slack/Linear/GitHub trigger path (if needed).
2. Add repo-level governance for autonomous PR flows.

Deliverable:

1. Event-driven multi-agent workflow beyond terminal-only mode.

### P7: Trading Program (Weeks 13-16) - Completed on 2026-04-14

1. Build MT5 adapter and market data ingestion.
2. Implement signal/risk/execution/audit split.
3. Complete backtest and demo validation gates.
4. Add local forecast-model lifecycle controls (`install-forecast-models.ps1`) for TiRex/Moirai assets under `Models\`.

Deliverable:

1. Demo-grade autonomous XAUUSD trader with full audit and controls.

### P8: Neural Multi-Model Mesh and Self-Repair Rollout (Next)

1. Activate per-role model routing from policy file.
2. Implement dynamic bridge registry with score/decay/promotion lifecycle.
3. Add bounded self-repair pipeline with rollback and regression guard.
4. Add persona controller (`Conservative`, `Balanced`, `Aggressive`) with policy-safe risk envelopes.
5. Add news-scalper bridge as optional signal source gated by veto policy.

Deliverable:

1. Adaptive multi-model system that self-optimizes routing and repairs while preserving hard safety boundaries.

## 15. KPI Framework

1. Task completion rate.
2. Mean time to resolution.
3. Tool-call success rate.
4. Token-per-completed-task.
5. Safety rule violation count.
6. Trading Sharpe, drawdown, and hit-rate metrics (trading track only).
7. Bridge reuse rate and bridge promotion precision.
8. Auto-repair success rate without manual intervention.

## 16. Risk Register

1. `Runaway autonomy risk` -> Mitigation: budget caps, policy checks, kill switch.
2. `Context bloat/token cost` -> Mitigation: retrieval-first, summary checkpoints.
3. `Tool misuse` -> Mitigation: allowlist and command-level validators.
4. `Model instability` -> Mitigation: fallback routes and profile failover.
5. `Trading loss escalation` -> Mitigation: strict risk agent veto authority.

## 17. Decision Gates

1. Gate 1: P1 signoff before memory/tooling expansion.
2. Gate 2: P3 signoff before interactive autonomous mode.
3. Gate 3: P6 signoff before any live trading exposure.

## 18. Documentation Control Mapping

When this plan advances, mandatory updates:

1. Runtime/profiles -> `DOC-020`, `DOC-030`
2. Integrations/connectors -> `DOC-040`
3. Governance/process changes -> `DOC-001`, `DOC-050`
4. Architecture/roadmap updates -> this `DOC-070`
5. Full-potential execution details -> `DOC-080`

## 19. Phase Status Snapshot

| Phase | Status | Date | Notes |
|------|--------|------|------|
| P0 | Complete | 2026-04-13 | Local llama.cpp baseline and controls in place |
| P1 | Complete | 2026-04-14 | Foundation build delivered and validated |
| P2 | Complete | 2026-04-14 | Memory layer, skills integration, and token reduction metrics delivered |
| P3 | Complete | 2026-04-14 | Policy-based tool router, browser worker, and tool auditing delivered |
| P4 | Complete | 2026-04-14 | Operator dashboard, mode switching, queue execution, and resume flows delivered |
| P5 | Complete | 2026-04-14 | Connector ingestion pipeline plus Onyx/OpenHands-lite patterns delivered with controlled local-first scope |
| P6 | Complete | 2026-04-14 | Event-trigger queue for Slack/Linear/GitHub-ready flows plus autonomous PR governance controls delivered |
| P7 | Complete | 2026-04-14 | MT5 adapter abstraction, signal/risk/execution/audit split, Gate A-C validation workflow, and forecast adapter hooks delivered |
| P8 | Complete (Baseline) | 2026-04-14 | Neural mesh runtime, bounded self-repair, persona controller, news integration, and benchmark-governance controls implemented; KPI tuning remains iterative |

## 20. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-14 | Team   | Initial detailed master plan based on full 30-repo reference review |
| 1.1.0   | 2026-04-14 | Team   | Marked Phase 1 complete and added phase status snapshot |
| 1.2.0   | 2026-04-14 | Team   | Marked Phase 2 complete with memory, skills, and token-efficiency evidence |
| 1.3.0   | 2026-04-14 | Team   | Marked Phase 3 complete with tool routing, browser integration, and audit logs |
| 1.4.0   | 2026-04-14 | Team   | Marked Phase 4 complete with interactive operator mode, queue controls, and resume support |
| 1.5.0   | 2026-04-14 | Team   | Marked Phase 5 complete with connector-ready ingestion and lightweight Onyx/OpenHands pattern integration |
| 1.6.0   | 2026-04-14 | Team   | Marked Phase 6 complete with event triggers and repo-level autonomous PR governance workflows |
| 1.7.0   | 2026-04-14 | Team   | Marked Phase 7 complete with autonomous XAUUSD trading track controls and gate-based validation flow |
| 1.8.0   | 2026-04-14 | Team   | Added forecast adapter extension for Phase 7 with TiRex/Moirai provider hooks and fallback strategy routing |
| 1.9.0   | 2026-04-14 | Team   | Added local forecast-model lifecycle controls and `Models\`-anchored forecast asset management |
| 1.10.0  | 2026-04-14 | Team   | Added approved multi-model role setup, neural-bridge mesh design, self-repair controls, and next-phase P8 rollout plan |
| 1.11.0  | 2026-04-14 | Team   | Added controlled cross-reference to DOC-080 for detailed full-potential execution planning |
| 1.12.0  | 2026-04-14 | Team   | Marked P8 baseline complete with implemented mesh runtime, persona/news integration, and benchmark promotion controls |
