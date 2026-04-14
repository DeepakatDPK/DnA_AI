# Models Registry

This file is the quick status board for all model folders in `D:\DnA AI\Models`.

Update this table whenever a model is added, download status changes, or capability notes are refined.

## Model Status Table

| Model Folder | Status | Capability (Update Me) | Primary Files | Approx Size (GB) | Notes |
|---|---|---|---:|---:|---|
| `Qwen2.5-VL-7B-Instruct-Q5_K_M` | Downloaded | `Vision + Multimodal` | 1 | 5.07 | Use for image/screenshot understanding tasks. |
| `Phi-3.5-mini-instruct-Q5_K_M` | Downloaded | `Reviewer / Fast LLM` | 1 | 2.62 | Good low-cost secondary validator model. |
| `Qwen3-Coder-30B-A3B-Instruct-Q5_K_M` | Downloaded | `Coding Assistant (Primary)` | 1 | 20.23 | Main coding model. |
| `Qwen3-Embedding-0.6B-GGUF` | Downloaded | `Memory Embeddings` | 1 | 0.60 | Added for vector memory / retrieval workflows. |
| `TiRex` | Downloaded | `Time-Series Forecast (XAUUSD)` | 2 | 0.28 | `model.ckpt` + `tirex.onnx`; used by `run-forecast-signal.ps1`. |
| `Moirai-2.0-R-small` | Downloaded | `Alt Forecast Model (Research)` | 1 | 0.05 | `model.safetensors`; runtime hook prepared via `uni2ts`. |
| `Forecast` | Downloaded | `HF Forecast Cache` | 1 | 0.13 | Hugging Face cache for forecast adapters. |
| `WideSeek-R1-4b.Q5_K_M` | Downloaded | `Low-RAM Fast Tasks` | 1 | 2.69 | Fast fallback model. |

## Suggested Capability Labels

Use short values in the `Capability` column, for example:

- `General chat`
- `Reasoning`
- `Coding assistant`
- `Low-RAM fallback`
- `Experimental`

## Update Rule

After every model change:

1. Update `Status`
2. Update `Capability`
3. Update `Primary Files` and `Approx Size (GB)`
