# DOC-130: Live Trading Readiness Checklist

## 1. Identification

- Document ID: `DOC-130`
- Version: `1.2.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`
- Owner: `DnA AI Project Team`

## 2. Purpose

Define mandatory checks before requesting `Gate D` unlock for limited live trading.

## 3. Policy Source

- `D:\DnA AI\governance\live-trading-readiness-policy.json`

This policy defines thresholds and required statuses used by automation.

## 4. Mandatory Preconditions

1. Gate status integrity:
   - `Gate A = passed`
   - `Gate B = passed`
   - `Gate C = passed`
   - `Gate D = locked`
2. Paper/sim trade evidence:
   - minimum trade count threshold satisfied
   - fail ratio under policy maximum
3. Benchmark evidence freshness:
   - latest benchmark report age within policy limit
   - benchmark run count above policy minimum
   - approval ratio above policy minimum
   - average token-reduction above policy minimum
4. Safety state:
   - `trading\config\KILL_SWITCH` must be absent for unlock request

## 5. Automation Command

Run the evaluator:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1" -AsJson
```

Optional report output:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\evaluate-live-trading-readiness.ps1" `
  -OutputFile "D:\DnA AI\runtime\benchmarks\live-readiness-latest.json" `
  -AsJson
```

## 6. Decision Rule

1. If `ready_for_gate_d_unlock = true`, proceed to manual approval workflow.
2. If `ready_for_gate_d_unlock = false`, resolve failed checks and re-run.

## 7. Manual Approval Package (Required)

1. Latest `evaluate-live-trading-readiness.ps1` JSON output.
2. Latest benchmark report file reference.
3. Latest `trading\gates\gate-status.json` snapshot.
4. Signed operator note confirming controlled rollout scope.

## 8. Current Evaluation Snapshot (2026-04-14)

Latest automated evaluation result:

1. `ready_for_gate_d_unlock = false`
2. Passed checks:
   - Gate statuses (`A/B/C passed`, `D locked`)
   - Paper-trade count threshold
   - Paper fail-ratio threshold
   - Benchmark recency, run count, token-reduction threshold
   - Kill-switch clear
3. Failing check:
   - `Minimum approval ratio` (`observed 0`, `required >= 0.6`)
4. Evaluator now selects benchmark reports from `runtime\benchmarks\benchmark*.json` to avoid non-benchmark files.

## 9. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-14 | Team   | Initial live-trading readiness checklist and automation references |
| 1.1.0   | 2026-04-14 | Team   | Added current evaluation snapshot and explicit failed-check visibility for Gate-D readiness tracking |
| 1.2.0   | 2026-04-14 | Team   | Clarified benchmark-file selection behavior in readiness evaluator and aligned snapshot notes |
