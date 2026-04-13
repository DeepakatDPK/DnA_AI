# DOC-040: Integrations and Any-Location Access

## 1. Identification

- Document ID: `DOC-040`
- Version: `1.0.0`
- Effective Date: `2026-04-13`
- Status: `Approved for Use`

## 2. Purpose

Define standard methods to run and integrate local LLM inference from any working directory, script, or application.

## 3. Any-Location Access (PowerShell Session)

Run once per session:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\set-llama-env.ps1"
```

Outcome:

- Adds `D:\DnA AI\llama.cpp\bin` to current session `PATH`
- Sets `LLAMA_MODELS_DIR` environment variable

## 4. Direct Binary Access from Any Folder

Use absolute path:

```powershell
& "D:\DnA AI\llama.cpp\bin\llama-cli.exe" -m "D:\DnA AI\Models\WideSeek-R1-4b.Q5_K_M\WideSeek-R1-4b.Q5_K_M.gguf" -cnv
```

## 5. API Integration Pattern

### 5.1 Start server

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\start-local-server.ps1" -Alias "local-llm"
```

### 5.2 OpenAI-compatible request

```powershell
curl http://127.0.0.1:8080/v1/chat/completions `
  -H "Content-Type: application/json" `
  -d "{\"model\":\"local-llm\",\"messages\":[{\"role\":\"user\",\"content\":\"Hello\"}]}"
```

## 6. Integration with External Tools

Any tool that supports OpenAI-compatible APIs can target:

- Base URL: `http://127.0.0.1:8080/v1`
- Model: alias set in server script (`local-llm` by default)
- API Key: only required if server launched with `-ApiKey`

## 7. Multi-Model Strategy

1. Keep small model for quick fallback.
2. Use larger model only when memory permits.
3. Use explicit `-Model` per execution for deterministic routing.

## 8. Security and Access Notes

1. Default host `127.0.0.1` limits access to local machine.
2. If binding to broader interfaces, enforce API key and network controls.
3. Do not store secrets in plain text files.

## 9. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial integration and any-location guide |
