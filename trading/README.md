# Trading Track (Phase 7)

This folder contains the demo-grade autonomous XAUUSD trading track with strict safety controls.

## Components

- `mt5/adapter.psm1`: MT5 adapter abstraction (sim/demo first).
- `strategies/xauusd-signal.ps1`: signal generation logic.
- `forecast/forecast_adapter.py`: provider-based forecasting adapter (`baseline`, `tirex`, `moirai` hook).
- `engine/trading-core.psm1`: signal/risk/execution/audit orchestration helpers.
- `config/risk-policy.json`: baseline risk policy.
- `config/forecast-policy.json`: forecast provider, fallback, and merge controls.
- `gates/gate-status.json`: phase gates (A-D) and evidence links.
- `data/`: market data files (runtime-generated or imported).
- `audit/`: execution logs, state, and backtest reports.

## Safety Notes

- Live execution is blocked by policy unless explicitly enabled and authorized.
- Kill switch file path is configured in `risk-policy.json`.
- All trade actions are written to audit logs.

## Forecast Usage

1. Configure provider policy with `scripts\set-forecast-provider.ps1`.
2. Install/refresh forecast model assets with `scripts\install-forecast-models.ps1 -IncludeMoirai`.
3. Test forecast output with `scripts\run-forecast-signal.ps1`.
4. `run-trading-cycle.ps1` auto-merges strategy and forecast signals when forecast policy is enabled.

Forecast model paths:

- `Models\TiRex\` (used by TiRex provider).
- `Models\Moirai-2.0-R-small\` (Moirai weights; hook runtime currently manual).
