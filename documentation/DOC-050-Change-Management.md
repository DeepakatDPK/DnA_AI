# DOC-050: Change Management and Documentation Update Policy

## 1. Identification

- Document ID: `DOC-050`
- Version: `1.5.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`

## 2. Purpose

Define mandatory controls to ensure code, scripts, runtime configuration, and documentation remain synchronized.

## 3. Policy Statement

Documentation updates are mandatory for every operational change.

No change is complete until:

1. Relevant docs are updated.
2. Version and revision history are updated.
3. Validation evidence is recorded in change notes.

## 4. Change Categories

1. Runtime changes:
   - llama.cpp version, binaries, backend, path changes
2. Script changes:
   - parameters, defaults, behavior, file locations
3. Model management changes:
   - model folder names, storage rules, shard handling
   - inventory updates in `Models\README.md`
4. Interface changes:
   - API host/port/auth, aliases, integration contracts
5. Release governance changes:
   - benchmark criteria, candidate-promotion thresholds, rollback conditions

## 5. Mandatory Update Matrix

1. If scripts change:
   - Update `DOC-030`
2. If installation/config changes:
   - Update `DOC-020`
3. If folder layout changes:
   - Update `DOC-010`
4. If model status/capability changes:
   - Update `Models\README.md`
5. If integration/access changes:
   - Update `DOC-040`
6. Any governance change:
   - Update `DOC-001` and this document
7. If benchmark/promotion policy changes:
   - Update `DOC-080` and `governance\candidate-promotion-policy.json`

## 6. Change Workflow (ISO-Style)

1. Plan change
2. Implement change
3. Validate command behavior
4. Record benchmark evidence for candidate-facing changes
5. Update documentation
6. Review and approve
7. Record revision history

## 7. Evidence Requirements

Each change record must contain:

- Date and author
- Modified files list
- Purpose and impact summary
- Validation command summary

## 8. Release Promotion Checklist (Phase 8)

Before promoting a new candidate profile (model-policy, bridge policy, repair profile), record:

1. Benchmark report path under `runtime\benchmarks\`
2. Candidate evaluation output from `scripts\evaluate-candidate-profile.ps1`
3. Explicit pass/fail decision against `governance\candidate-promotion-policy.json`
4. Rollback instruction reference (previous stable profile and reversion command/path)

## 9. Non-Conformance Rule

A change without matching documentation update is non-conformant and must be corrected before closure.

## 10. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial change management policy |
| 1.1.0   | 2026-04-14 | Team   | Added governance trace for phased multi-agent delivery, including operator mode controls and queue/recovery workflows |
| 1.2.0   | 2026-04-14 | Team   | Added phase-trace requirement for connector ingestion and platform expansion pattern changes |
| 1.3.0   | 2026-04-14 | Team   | Added change-governance requirements for event triggers and autonomous PR automation controls |
| 1.4.0   | 2026-04-14 | Team   | Added change-governance requirements for trading strategy/risk policy/gate-control updates |
| 1.5.0   | 2026-04-14 | Team   | Added Phase 8 benchmark/promotion governance requirements and rollback evidence checklist |
