#!/usr/bin/env python
import argparse
import csv
import json
import os
import statistics
import sys
from pathlib import Path


def configure_local_hf_cache():
    project_root = Path(__file__).resolve().parents[2]
    cache_root = project_root / "Models" / "Forecast" / "hf-cache"
    hub_cache = cache_root / "hub"
    cache_root.mkdir(parents=True, exist_ok=True)
    hub_cache.mkdir(parents=True, exist_ok=True)

    # Keep Hugging Face assets local to this project.
    os.environ.setdefault("HF_HOME", str(cache_root))
    os.environ.setdefault("HF_HUB_CACHE", str(hub_cache))
    os.environ.setdefault("HUGGINGFACE_HUB_CACHE", str(hub_cache))
    os.environ.setdefault("HF_HUB_DISABLE_SYMLINKS_WARNING", "1")

    return project_root, cache_root


PROJECT_ROOT, FORECAST_CACHE_ROOT = configure_local_hf_cache()


def load_closes(csv_path: str):
    closes = []
    path = Path(csv_path)
    if not path.exists():
        raise FileNotFoundError(f"Data file not found: {csv_path}")

    with path.open("r", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            raw = row.get("close", "")
            try:
                closes.append(float(raw))
            except Exception:
                continue
    return closes


def baseline_forecast(closes, window=64):
    if len(closes) < max(12, window // 2):
        return {
            "available": False,
            "provider": "baseline",
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": "Insufficient close data for baseline forecast.",
        }

    tail = closes[-window:] if len(closes) >= window else closes[:]
    n = len(tail)

    x_mean = (n - 1) / 2.0
    y_mean = sum(tail) / n

    numerator = 0.0
    denominator = 0.0
    for i, y_val in enumerate(tail):
        dx = i - x_mean
        numerator += dx * (y_val - y_mean)
        denominator += dx * dx

    slope = numerator / denominator if denominator > 0 else 0.0

    diffs = [tail[i] - tail[i - 1] for i in range(1, len(tail))]
    diff_std = statistics.pstdev(diffs) if len(diffs) > 1 else 0.0
    threshold = max(0.05, diff_std * 0.20)

    predicted = tail[-1] + slope

    if slope > threshold:
        action = "buy"
    elif slope < -threshold:
        action = "sell"
    else:
        action = "hold"

    denom = max(threshold * 4.0, 1e-6)
    confidence = min(0.95, max(0.35, abs(slope) / denom))
    if action == "hold":
        confidence = min(confidence, 0.50)

    return {
        "available": True,
        "provider": "baseline",
        "action": action,
        "confidence": round(float(confidence), 4),
        "predicted_next_close": round(float(predicted), 6),
        "slope": round(float(slope), 6),
        "threshold": round(float(threshold), 6),
        "reason": "Slope/volatility baseline forecast.",
    }


def tirex_forecast(closes, context_length=128, prediction_length=1):
    try:
        import numpy as np
        import torch
        from tirex import load_model
    except Exception as exc:
        return {
            "available": False,
            "provider": "tirex",
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": f"tirex runtime not available: {exc}",
        }

    if len(closes) < 16:
        return {
            "available": False,
            "provider": "tirex",
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": "Insufficient close data for TiRex context.",
        }

    try:
        model_ref = "NX-AI/TiRex"
        local_repo_dir = PROJECT_ROOT / "Models" / "TiRex"
        local_repo_dir.mkdir(parents=True, exist_ok=True)
        model = load_model(
            model_ref,
            hf_kwargs={
                "local_dir": str(local_repo_dir),
            },
        )
        context = closes[-context_length:] if len(closes) >= context_length else closes[:]
        context_tensor = torch.tensor(context, dtype=torch.float32).unsqueeze(0)
        _, mean = model.forecast(context=context_tensor, prediction_length=prediction_length)

        if hasattr(mean, "detach"):
            arr = mean.detach().cpu().numpy().reshape(-1)
        elif hasattr(mean, "numpy"):
            arr = mean.numpy().reshape(-1)
        else:
            arr = np.array(mean).reshape(-1)

        if arr.size == 0:
            raise RuntimeError("TiRex returned empty mean forecast array.")

        predicted = float(arr[0])
        last_close = float(closes[-1])
        delta = predicted - last_close

        threshold = max(0.05, abs(last_close) * 0.00003)
        if delta > threshold:
            action = "buy"
        elif delta < -threshold:
            action = "sell"
        else:
            action = "hold"

        confidence = min(0.95, max(0.45, abs(delta) / (threshold * 6.0)))
        if action == "hold":
            confidence = min(confidence, 0.55)

        return {
            "available": True,
            "provider": "tirex",
            "action": action,
            "confidence": round(float(confidence), 4),
            "predicted_next_close": round(predicted, 6),
            "last_close": round(last_close, 6),
            "delta": round(delta, 6),
            "model_ref": model_ref,
            "reason": "TiRex one-step forecast.",
        }
    except Exception as exc:
        return {
            "available": False,
            "provider": "tirex",
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": f"TiRex inference failed: {exc}",
        }


def moirai_forecast(closes):
    try:
        import uni2ts  # noqa: F401
    except Exception as exc:
        return {
            "available": False,
            "provider": "moirai",
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": f"uni2ts runtime not available: {exc}",
        }

    return {
        "available": False,
        "provider": "moirai",
        "action": "hold",
        "confidence": 0.0,
        "predicted_next_close": None,
        "reason": "Moirai adapter hook installed. Configure custom uni2ts inference runner for production.",
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--provider", required=True, choices=["baseline", "tirex", "moirai"])
    parser.add_argument("--data-file", required=True)
    parser.add_argument("--window", type=int, default=64)
    parser.add_argument("--prediction-length", type=int, default=1)
    args = parser.parse_args()

    try:
        closes = load_closes(args.data_file)
    except Exception as exc:
        print(json.dumps({
            "available": False,
            "provider": args.provider,
            "action": "hold",
            "confidence": 0.0,
            "predicted_next_close": None,
            "reason": str(exc),
        }))
        return 0

    if args.provider == "baseline":
        result = baseline_forecast(closes, window=args.window)
    elif args.provider == "tirex":
        result = tirex_forecast(closes, context_length=max(32, args.window), prediction_length=max(1, args.prediction_length))
    else:
        result = moirai_forecast(closes)

    print(json.dumps(result, ensure_ascii=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
