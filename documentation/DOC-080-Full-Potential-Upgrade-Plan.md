# DOC-080: Full-Potential Upgrade Plan

## 1. Identification

- Document ID: `DOC-080`
- Version: `1.1.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`
- Owner: `DnA AI Project Team`
- Parent Plan: `DOC-070-Multi-Agent-Platform-Master-Plan.md`

## 2. Purpose

Define a detailed, execution-ready roadmap to evolve `DnA AI` to full local-first capability across:

1. Multi-model orchestration
2. Self-evolving and self-repairing agent loops
3. Visual reasoning and browser intelligence
4. Memory compression and long-horizon context control
5. News-aware trading intelligence with strict veto governance
6. Persona-driven behavior control

## 3. Baseline Snapshot (As of 2026-04-14)

Current implemented baseline:

1. Local `llama.cpp` runtime and model launch workflows
2. Planner/executor/reviewer orchestrator flow
3. Memory APIs and context compression checkpoints
4. Tool router and browser worker
5. Operator mode and queue processing
6. Trading track with risk gates A-C passing, D locked
7. Forecast adapter with `TiRex` + baseline fallback and optional `Moirai` research path
8. Multi-model neural mesh policy file present:
   `agents\orchestrator\multi-model-neural-mesh-policy.json`

## 4. Target Full-Potential State

The platform is considered at full potential when:

1. Role-to-model routing is dynamic, policy-driven, and measurable
2. Adaptive role bridges are learned and promoted from successful runs
3. Repair loops can autonomously recover from most code/test failures
4. Memory cost remains bounded while task quality improves
5. Visual and web context are first-class inputs to planning and validation
6. Trading decisions combine strategy, forecast, and news with deterministic veto
7. Persona modes alter behavior safely without bypassing policy gates
8. Every autonomous action is auditable, replayable, and rollback-safe

## 5. Model Role Architecture (Approved)

1. `Qwen3-Coder-30B-A3B-Instruct-Q5_K_M`:
   Strategic planning and code execution
2. `Phi-3.5-mini-instruct-Q5_K_M`:
   Fast helper for triage, draft checks, and cheap pre-filtering
3. `WideSeek-R1-4b.Q5_K_M`:
   Reviewer and veto assistant signal (policy gates remain final authority)
4. `Qwen2.5-VL-7B-Instruct-Q5_K_M`:
   Visual analyst for screenshots/doc/image reasoning
5. `Qwen3-Embedding-0.6B-GGUF`:
   Embedding model for memory compression and retrieval
6. `TiRex` + `baseline`:
   Forecast layer primary and fallback
7. `Moirai-2.0-R-small`:
   Experimental forecast path (research mode)

## 6. Workstream Plan

### 6.1 Workstream A: Neural Mesh Runtime

Objective:
Move from static role order to adaptive bridge mesh.

Implementation scope:

1. Read and enforce `multi-model-neural-mesh-policy.json` in orchestrator runtime
2. Add `bridge-registry.json` with weight, decay, success-rate, and sample-count
3. Add bridge creation and pruning logic
4. Persist bridge decisions to audit logs

Primary outputs:

1. `agents\orchestrator\run-task.ps1` enhancements
2. `runtime\config\bridge-registry.json` (runtime generated)
3. `runtime\logs\bridge-decisions.jsonl`

Exit criteria:

1. Role routing uses per-role model mapping
2. Bridge reuse rate > 40% after warm-up window
3. No policy bypass through adaptive bridges

### 6.2 Workstream B: Strategic Planning + Code Repair

Objective:
Achieve reliable autonomous code correction with bounded retries.

Implementation scope:

1. Add repair loop: `diagnose -> patch -> validate -> review -> decide`
2. Enforce max repair cycles and rollback-on-failure
3. Add failure classifier (syntax, test, runtime, policy, dependency)
4. Add patch quality checks before merge decisions

Primary outputs:

1. `scripts\run-multi-agent-task.ps1` repair mode options
2. `agents\orchestrator\run-task.ps1` repair pipeline
3. `runtime\logs\repair-cycle.jsonl`

Exit criteria:

1. >= 60% automatic recovery of known non-policy failures
2. Zero silent merges after failed validation
3. Mean retries per successful repair <= 2.0

### 6.3 Workstream C: Memory Compression and Retrieval

Objective:
Increase long-horizon recall while reducing token load.

Implementation scope:

1. Tiered memory stores: raw, compressed, procedural
2. Duplicate and stale memory suppression
3. Query-aware retrieval with confidence scoring
4. Auto-promotion of repeated successful playbooks

Primary outputs:

1. `memory\long_term\procedural-memory.jsonl`
2. `memory\long_term\compression-index.json`
3. Enhancements to `agents\orchestrator\memory.psm1`

Exit criteria:

1. >= 45% context reduction vs naive baseline
2. No measurable drop in task success quality
3. Retrieval hit-rate trend is stable or improving

### 6.4 Workstream D: Visual + Browser Intelligence

Objective:
Convert visual/web observations into actionable, structured evidence.

Implementation scope:

1. Add visual parser output schema
2. Add screenshot/page extraction confidence metadata
3. Integrate visual evidence into planner and reviewer prompts
4. Add source trace links in job artifacts

Primary outputs:

1. Structured visual evidence objects in `runtime\jobs\<job>\`
2. Updates to browser worker prompt and response handling

Exit criteria:

1. Visual tasks produce structured evidence with confidence
2. Reviewer can cite visual evidence deterministically

### 6.5 Workstream E: News Scalper and Trading Intelligence

Objective:
Add news-aware decision inputs with strict risk gating.

Implementation scope:

1. Add news ingestion adapters (calendar + headlines)
2. Build impact scoring and time-decay model
3. Merge signals: strategy + forecast + news
4. Add news blackout and spread-volatility veto conditions

Primary outputs:

1. `trading\news\` module set
2. `trading\config\news-policy.json`
3. Extended `run-trading-cycle.ps1` merge logic

Exit criteria:

1. News signal is auditable and replayable
2. Gate outcomes remain deterministic under replay
3. No live-mode unlock until policy and validation thresholds pass

### 6.6 Workstream F: Persona Controller

Objective:
Provide safe behavioral tuning without changing core safety policy.

Implementation scope:

1. Implement persona modes: `conservative`, `balanced`, `aggressive`
2. Map persona to confidence thresholds, retry aggressiveness, and risk multiplier
3. Keep deterministic veto unchanged across personas

Primary outputs:

1. `runtime\config\persona-profile.json`
2. Persona switch commands in operator tooling

Exit criteria:

1. Persona changes are immediate and auditable
2. Safety gates remain invariant across personas

### 6.7 Workstream G: Evaluation, Benchmarking, and Release Governance

Objective:
Promote only changes that improve quality without raising risk.

Implementation scope:

1. Build benchmark suite for coding, retrieval, visual, and trading decisions
2. Add canary profile testing
3. Add promotion rules for bridge/model-policy updates
4. Add rollback packs for failed candidate rollout

Primary outputs:

1. `runtime\benchmarks\` reports
2. `governance\candidate-promotion-policy.json`
3. Release checklist integrated into `DOC-050`

Exit criteria:

1. Every promotion has benchmark evidence
2. Regression failures trigger automatic rollback

### 6.8 Implementation Completion Snapshot (2026-04-14)

Status against workstreams:

1. Workstream A (`Neural Mesh Runtime`): implemented  
   Delivered `mesh-runtime.psm1`, role-model routing, bridge registry persistence, and bridge-decision audit logs.
2. Workstream B (`Strategic Planning + Code Repair`): implemented  
   Delivered bounded repair cycles in orchestrator with repair telemetry and reviewer-driven pass/fail gate.
3. Workstream C (`Memory Compression and Retrieval`): implemented  
   Delivered procedural memory and compression index maintenance/promote flows.
4. Workstream D (`Visual + Browser Intelligence`): implemented baseline  
   Delivered structured evidence output (`extracted_facts`, `risk_flags`, `confidence`) in browser-agent flow.
5. Workstream E (`News Scalper and Trading Intelligence`): implemented  
   Delivered news module, policy file, event append utility, and trading-cycle news merge/veto path.
6. Workstream F (`Persona Controller`): implemented  
   Delivered runtime persona profile controls and persona-aware orchestration/trading behavior.
7. Workstream G (`Evaluation, Benchmarking, and Release Governance`): implemented baseline  
   Delivered benchmark report generator, candidate-promotion policy, and candidate evaluator command.

## 7. Phase Timeline (Recommended)

1. Phase P8.1 (Week 1-2):
   Neural mesh runtime + bridge registry
2. Phase P8.2 (Week 3-4):
   Self-repair loop + rollback controls
3. Phase P8.3 (Week 5-6):
   Memory compression tiering + retrieval upgrades
4. Phase P8.4 (Week 7-8):
   Visual evidence pipeline + browser hardening
5. Phase P8.5 (Week 9-11):
   News scalper + signal merge + veto expansion
6. Phase P8.6 (Week 12):
   Persona controller + operator controls
7. Phase P8.7 (Week 13-14):
   Benchmark gates + canary + release governance

## 8. KPI Targets

1. Task completion success: `>= 80%` in bounded autonomous mode
2. Auto-repair success: `>= 60%` for non-policy failures
3. Context/token reduction: `>= 45%` vs naive prompt assembly
4. Bridge promotion precision: `>= 70%`
5. Safety violations in promoted profiles: `0`
6. Trading decision trace completeness: `100%` auditable records

## 9. Risk Register (Upgrade Program)

1. Over-adaptation risk:
   Mitigation: bridge promotion thresholds + decay + canary gating
2. Model overfitting to local task patterns:
   Mitigation: benchmark diversity and holdout task sets
3. Trading overreaction to news noise:
   Mitigation: event confidence threshold + cooldown + veto
4. Repair loop runaway:
   Mitigation: bounded cycles + mandatory rollback
5. Persona misuse:
   Mitigation: deterministic gates are non-overridable

## 10. High-Impact Suggestions

1. Treat deterministic policy gates as the final veto authority in all modes.
2. Keep at most two heavy models active concurrently; load other roles on demand.
3. Use `TradingAgents-main`, `deer-flow-main`, and `hermes-agent-main` as pattern sources, not direct stack replacement.
4. Add nightly synthetic regression tasks to train bridge selection reliability.
5. Reserve live trading progression for a separate `Gate E` (post-Gate D probation window).

## 11. Post-Baseline Next Actions (Optimization Queue)

1. Improve reviewer pass-rate calibration to reduce unnecessary repair retries in simulate mode.
2. Add richer visual evidence extraction beyond first-page text (image/table metadata and source citation fields).
3. Expand benchmark task pool and enforce minimum run-count policy before any profile promotion.
4. Add automated rollback execution script that consumes promotion-evaluation outputs.
5. Track KPI trends weekly (`task success`, `token reduction`, `bridge precision`) and tune thresholds.

## 12. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-14 | Team   | Initial full-potential upgrade roadmap with phased execution, KPI gates, and architecture suggestions |
| 1.1.0   | 2026-04-14 | Team   | Added implementation-completion snapshot and shifted immediate queue to post-baseline optimization priorities |
