# DOC-001: Document Control

## 1. Identification

- Document ID: `DOC-001`
- Title: `Document Control`
- Version: `1.5.0`
- Owner: `DnA AI Project Team`
- Effective Date: `2026-04-14`
- Classification: `Internal`
- Status: `Approved for Use`

## 2. Purpose

Define a controlled process for creating, reviewing, updating, and approving project documentation for local LLM operations.

## 3. Scope

Applies to all documentation under:

- `D:\DnA AI\README.md`
- `D:\DnA AI\documentation\*.md`

## 4. Normative References (ISO-Style Alignment)

- ISO 9001 principles for documented information control
- ISO/IEC/IEEE 26514 principles for user documentation structure
- Internal project operational requirements

Note: This documentation follows an ISO-style structure and controls, but is not a formal certification statement.

## 5. Roles and Responsibilities

- Owner: Maintains technical correctness and release readiness.
- Reviewer: Validates completeness, clarity, and consistency.
- Approver: Confirms document status as approved for operational use.

## 6. Document Lifecycle

1. Draft
2. Review
3. Approved
4. Superseded
5. Archived

## 7. Versioning Rule

- Major: Breaking operational or structural change.
- Minor: New section or new documented procedure.
- Patch: Clarification, typo, non-breaking correction.

Format: `MAJOR.MINOR.PATCH`

## 8. Change Traceability Requirement

Every operational change must include:

- Changed files list
- Reason for change
- Validation evidence (command output summary)
- Documentation updates in affected `DOC-*` files
- For candidate/policy promotion: benchmark report and promotion decision evidence

## 9. Review and Update Frequency

- Scheduled review: Monthly
- Event-driven review: Immediately after any script/path/procedure change

## 10. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial controlled documentation baseline |
| 1.1.0   | 2026-04-14 | Team   | Added phase-driven update governance alignment for multi-agent platform expansion |
| 1.2.0   | 2026-04-14 | Team   | Added connector-ingestion and pattern-expansion documentation control coverage |
| 1.3.0   | 2026-04-14 | Team   | Added event-driven automation and autonomous PR governance documentation control coverage |
| 1.4.0   | 2026-04-14 | Team   | Added trading-track documentation control coverage for MT5 adapter, risk policy, and gate lifecycle artifacts |
| 1.5.0   | 2026-04-14 | Team   | Added Phase 8 documentation-control requirement for benchmark evidence and candidate-promotion decisions |
