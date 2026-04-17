# DOC-140: Python Control-Plane Improvement Analysis

## 1. Identification

- Document ID: `DOC-140`
- Version: `1.0.0`
- Effective Date: `2026-04-17`
- Status: `Approved for Use`

## 2. Purpose

Capture the improvement roadmap for the Python-first control-plane migration (`scripts\dna_ai.py`) with priority, impact, and implementation guidance.

## 3. Baseline Snapshot (2026-04-17)

Validation executed:

1. `python scripts\dna_ai.py quality-audit --include-dashboard-smoke --as-json`
2. `python scripts\dna_ai.py list-scripts --json`
3. `python scripts\dna_ai.py models --numbered`
4. `python scripts\dna_ai.py connector list --json`
5. `python scripts\dna_ai.py connector ingest --connector-name documentation-files`
6. `python scripts\dna_ai.py connector query --query "operations runbook" --json`

Observed baseline:

1. Python control plane is operational and can bridge all existing PowerShell scripts.
2. Native Python commands for model lifecycle and connector ingestion are stable.
3. Quality audit and dashboard smoke checks pass (`error_count = 0`).
4. Launcher files now route through Python entrypoint successfully.

## 4. Improvement Opportunities

### 4.1 Priority P0 (High impact, do next)

1. Add command-level allowlist for `dna_ai.py script`.
   - Why: Prevent unsafe script invocation from accidental or unauthorized commands.
   - Scope: Restrict to known scripts, optional override flag for admin mode.

2. Add structured runtime logs for Python commands.
   - Why: Improve observability and troubleshooting without parsing console output.
   - Scope: Write JSONL command logs under `runtime\logs\python-control-plane.jsonl`.

3. Add timeout and retry controls for network ingestion (`url-feed/api/webhook`).
   - Why: Avoid hanging fetch calls and improve reliability on unstable sources.
   - Scope: CLI flags for timeout/retries/backoff.

### 4.2 Priority P1 (Medium impact, near-term)

1. Implement native Python replacements for high-frequency PowerShell scripts:
   - `start-visual-dashboard.ps1` (or minimal Python HTTP wrapper controller)
   - `run-dashboard-smoke.ps1`
   - `run-quality-audit.ps1`
   - Why: Reduce cross-runtime complexity and remove bridge dependency from core paths.

2. Add test coverage for `dna_ai.py`.
   - Why: Prevent regressions as command surface grows.
   - Scope: Unit tests for parser routing, model resolution, connector ingestion/query scoring.

3. Add schema validation for connector registry on load/save.
   - Why: Catch malformed registry files early.
   - Scope: Validate required fields (`name`, `type`, `source`, `enabled`).

### 4.3 Priority P2 (Enhancements)

1. Add `--output json|table|plain` format standardization across all commands.
2. Add optional `venv` bootstrap script and `requirements.txt` for deterministic Python runtime.
3. Add optional metrics endpoint for command latency and failures.
4. Add model benchmark subcommand (`dna_ai.py benchmark`) with profile comparison output.

## 5. Recommended Execution Plan

1. Deliver P0 in one hardening sprint before expanding feature scope.
2. Deliver P1 in two incremental batches:
   - Batch A: native `quality-audit` + tests
   - Batch B: native dashboard smoke + dashboard launcher orchestration
3. Execute P2 only after P0/P1 validation baseline is stable for at least one release cycle.

## 6. Acceptance Criteria for Next Iteration

1. `dna_ai.py script` blocked commands are denied by default and audited.
2. Python command log file present with command, args, exit code, duration, timestamp.
3. Network connector ingest supports configurable timeout/retry and never hangs indefinitely.
4. At least 20 automated tests exist for `dna_ai.py` core behaviors.
5. Native Python quality audit path passes with no PowerShell bridge dependency.

## 7. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-17 | Team   | Initial Python control-plane improvement analysis and prioritized roadmap |
