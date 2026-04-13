# DOC-030: Operations Runbook

## 1. Identification

- Document ID: `DOC-030`
- Version: `1.0.0`
- Effective Date: `2026-04-13`
- Status: `Approved for Use`

## 2. Purpose

Provide a repeatable operational runbook for local model discovery, interactive chat, API serving, and health checks.

## 3. Operational Scripts

- `D:\DnA AI\scripts\find-gguf-model.ps1`
- `D:\DnA AI\scripts\set-llama-env.ps1`
- `D:\DnA AI\scripts\run-local-chat.ps1`
- `D:\DnA AI\scripts\start-local-server.ps1`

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
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-local-chat.ps1" -GpuLayers 0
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
   - Use smaller model or set `-GpuLayers 0`.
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
