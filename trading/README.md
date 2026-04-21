# Trading Track (Phase 7)

This folder contains the demo-grade autonomous XAUUSD trading track with strict safety controls.

## Components

- `mt5/adapter.psm1`: MT5 adapter abstraction (sim/demo first).
- `mt5/mt5_bridge.py`: optional Python bridge to MetaTrader 5 terminal for live tick/position/order access.
- `mt5/requirements.txt`: Python dependency list for MT5 bridge.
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

## Live News and Sentiment

- News signal pipeline supports:
  - local JSONL events (`trading/data/news-events.jsonl`)
  - RSS feed (`news-policy.json`)
  - optional X/Twitter recent search fetch (requires bearer token env var)
- Set X bearer token in environment:
  - `$env:DNA_X_BEARER_TOKEN="..."`
- Configure X query and enable X ingestion:
  - `scripts\set-news-policy.ps1 -Enabled $true -XEnabled $true -XQuery "(gold OR xauusd OR fomc) lang:en -is:retweet"`

## MT5 Bridge Enablement

1. Install bridge runtime dependency:
   - `pip install -r D:\DnA AI\trading\mt5\requirements.txt`
2. Enable bridge for PowerShell session:
   - `$env:DNA_MT5_BRIDGE_ENABLED="1"`
3. Optional custom Python path:
   - `$env:DNA_MT5_PYTHON="C:\Path\To\python.exe"`
4. Optional MT5 password env var:
   - `$env:DNA_MT5_AUTH="<your_mt5_auth>"`

Live snapshot commands:

- Single snapshot:
  - `powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\get-live-trading-snapshot.ps1" -Mode demo -AsJson`
- Continuous watcher:
  - `powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\watch-live-pnl.ps1" -Mode demo -IntervalSec 3`

## Forecast Usage

1. Configure provider policy with `scripts\set-forecast-provider.ps1`.
2. Install/refresh forecast model assets with `scripts\install-forecast-models.ps1 -IncludeMoirai`.
3. Test forecast output with `scripts\run-forecast-signal.ps1`.
4. `run-trading-cycle.ps1` auto-merges strategy and forecast signals when forecast policy is enabled.

Forecast model paths:

- `Models\TiRex\` (used by TiRex provider).
- `Models\Moirai-2.0-R-small\` (Moirai weights; hook runtime currently manual).

