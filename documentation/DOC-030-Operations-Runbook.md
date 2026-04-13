# DOC-030: Operations Runbook

## 1. Identification

- Document ID: `DOC-030`
- Version: `1.3.0`
- Effective Date: `2026-04-13`
- Status: `Approved for Use`

## 2. Purpose

Provide a repeatable operational runbook for local model discovery, interactive chat, API serving, and health checks.

Default runtime profile is `dynamic-max` (adaptive GPU + CPU + RAM).

## 3. Operational Scripts

- `D:\DnA AI\scripts\find-gguf-model.ps1`
- `D:\DnA AI\scripts\set-llama-env.ps1`
- `D:\DnA AI\scripts\run-local-chat.ps1`
- `D:\DnA AI\scripts\start-local-server.ps1`
- `D:\DnA AI\scripts\open-llama-shell.ps1`
- `D:\DnA AI\Open-llama.cpp-Terminal.cmd`
- `D:\DnA AI\Open llama.cpp Terminal.lnk`

## 3.1 One-Click Launcher

Double-click:

- `D:\DnA AI\Open llama.cpp Terminal.lnk`

This opens a PowerShell terminal that:

1. Activates the local `llama.cpp` session environment.
2. Sets working folder to `D:\DnA AI`.
3. Lists numbered model options by folder.
4. Prompts for model number (`1`, `2`, `3`, ...), then launches selected model.

Behavior notes:

1. Single-file models show `Ready`.
2. Sharded models show `sharded X/Y`.
3. Incomplete shard sets show `Downloading` and are not launched.

## 4. Standard Operation Sequence

### Step 1: Configure Session

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-llama-env.ps1"
```

### Step 2: Validate Available Models

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\find-gguf-model.ps1"
```

### Step 3: Run Interactive Chat

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1"
```

### Step 4: Run Single-Turn Prompt (Non-Interactive)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" `
  -SingleTurn `
  -Prompt "Write one line about local AI."
```

### Step 5: Start Local API Server

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1"
```

Default endpoint:

- `http://127.0.0.1:8080`

## 5. API Test Procedure

```powershell
curl http://127.0.0.1:8080/v1/chat/completions `
  -H "Content-Type: application/json" `
  -d "{\"model\":\"local-llm\",\"messages\":[{\"role\":\"user\",\"content\":\"Say hello\"}]}"
```

## 6. Parameterized Execution Examples

### Specify model path

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" `
  -Model "D:\DnA AI\Models\WideSeek-R1-4b.Q5_K_M\WideSeek-R1-4b.Q5_K_M.gguf"
```

### Specify model folder

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" `
  -Model "WideSeek-R1-4b.Q5_K_M"
```

### CPU-only mode

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" -PerformanceProfile cpu-only
```

### Balanced mode

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" -PerformanceProfile balanced
```

### Explicit NVIDIA max mode

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" -PerformanceProfile nvidia-max
```

### Explicit dynamic max mode

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" -PerformanceProfile dynamic-max
```

### Protected API

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1" `
  -ApiKey "replace-with-strong-key"
```

### Custom bind host and port

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1" `
  -ListenHost "0.0.0.0" `
  -Port 8081
```

## 7. Health and Troubleshooting

1. `invalid argument`:
   - Re-check current flags with `llama-cli.exe --help`.
2. Missing model:
   - Ensure `.gguf` files exist and paths are correct.
3. Out of memory:
   - Use smaller model or switch to `-PerformanceProfile balanced` or `cpu-only`.
4. API connection failure:
   - Verify server process is running and port `8080` is open.

## 8. Runbook Controls

1. Do not modify scripts without updating `DOC-030`.
2. Keep default examples runnable after every change.
3. Record major runtime changes in `DOC-050`.

## 9. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial runbook |
| 1.1.0   | 2026-04-13 | Team   | Added adaptive dynamic profile defaults and profile modes |
| 1.2.0   | 2026-04-13 | Team   | Set NVIDIA-max as default profile and added explicit mode examples |
| 1.3.0   | 2026-04-13 | Team   | Reset default profile to dynamic-max while keeping nvidia-max as optional |
