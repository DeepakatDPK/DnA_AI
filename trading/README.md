# Trading Track (Phase 7)

This folder contains the demo-grade autonomous XAUUSD trading track with strict safety controls.

## Components

- `mt5/adapter.psm1`: MT5 adapter abstraction (sim/demo first).
- `strategies/xauusd-signal.ps1`: signal generation logic.
- `engine/trading-core.psm1`: signal/risk/execution/audit orchestration helpers.
- `config/risk-policy.json`: baseline risk policy.
- `gates/gate-status.json`: phase gates (A-D) and evidence links.
- `data/`: market data files (runtime-generated or imported).
- `audit/`: execution logs, state, and backtest reports.

## Safety Notes

- Live execution is blocked by policy unless explicitly enabled and authorized.
- Kill switch file path is configured in `risk-policy.json`.
- All trade actions are written to audit logs.
