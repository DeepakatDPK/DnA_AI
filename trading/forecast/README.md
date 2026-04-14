# Forecast Adapter

This module adds provider-based forecasting for XAUUSD signal generation.

## Providers

- `baseline`: internal slope + volatility heuristic.
- `tirex`: uses `NX-AI/TiRex` when `tirex-ts` runtime is available.
- `moirai`: hook adapter for `Salesforce/moirai-2.0-R-small` (requires custom `uni2ts` runtime setup).

## Files

- `forecast_adapter.py`: python runtime adapter used by PowerShell pipeline.
- `requirements.txt`: pinned forecast runtime package versions.

## Notes

- Install model assets locally with `scripts\install-forecast-models.ps1 -IncludeMoirai`.
- Optional runtime install from pinned versions:
  `python -m pip install -r D:\DnA AI\trading\forecast\requirements.txt`
- TiRex inference loads from `Models\TiRex\` (model ID fallback: `NX-AI/TiRex`).
- HF cache is constrained to `Models\Forecast\hf-cache`.
- Current validated runtime set: `torch 2.4.1`, `tirex-ts 1.4.1`, `uni2ts 2.0.0`.
- If provider runtime is unavailable, the trading pipeline automatically falls back to baseline forecast.
- Forecast usage is controlled by `trading/config/forecast-policy.json`.
