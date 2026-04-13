# DOC-020: Installation and Configuration (llama.cpp)

## 1. Identification

- Document ID: `DOC-020`
- Version: `1.0.0`
- Effective Date: `2026-04-13`
- Status: `Approved for Use`

## 2. Purpose

Define the standard method to install and configure `llama.cpp` for local LLM inference in this workspace.

## 3. Preconditions

1. Windows system with PowerShell.
2. Network access for installation and model downloads.
3. Sufficient RAM/VRAM for chosen model sizes.

## 4. Standard Installation Procedure

### 4.1 Install via Winget

```powershell
winget install --id ggml.llamacpp --exact --accept-source-agreements --accept-package-agreements
```

### 4.2 Copy Runtime into Project

```powershell
New-Item -ItemType Directory -Force -Path "D:\DnA AI\llama.cpp\bin" | Out-Null
Copy-Item -Path "C:\Users\<USER>\AppData\Local\Microsoft\WinGet\Packages\ggml.llamacpp_Microsoft.Winget.Source_8wekyb3d8bbwe\*" `
  -Destination "D:\DnA AI\llama.cpp\bin" -Recurse -Force
```

Replace `<USER>` with the local Windows username.

## 5. Verification Procedure

### 5.1 Verify Binaries

```powershell
& "D:\DnA AI\llama.cpp\bin\llama-cli.exe" --version
& "D:\DnA AI\llama.cpp\bin\llama-server.exe" --help
```

Expected outcome:

- Command returns version/help
- No missing DLL error

## 6. Model Placement Standard

Models must be stored in:

- `D:\DnA AI\Models\<ModelName>\<file>.gguf`

Example:

- `D:\DnA AI\Models\WideSeek-R1-4b.Q5_K_M\WideSeek-R1-4b.Q5_K_M.gguf`

## 7. Download Methods

### 7.1 Using `llama-cli` direct HF repo

```powershell
& "D:\DnA AI\llama.cpp\bin\llama-cli.exe" -hf "<user>/<repo>:Q4_K_M"
```

### 7.2 Using Hugging Face CLI

```powershell
hf download <repo_id> <file.gguf> --local-dir "D:\DnA AI\Models\<ModelFolder>"
```

For private/gated models, authenticate first:

```powershell
hf auth login
```

## 8. Configuration Guidance

1. GPU layers:
   - `-ngl auto` recommended default
   - `-ngl 0` for CPU-only fallback
2. Performance profile (`run-local-chat.ps1` / `start-local-server.ps1`):
   - `dynamic-max` (default): maximize adaptive use of GPU + CPU + RAM
   - `nvidia-max`: prioritize NVIDIA GPU (`Vulkan1`) with full layer offload
   - `balanced`: reduce memory pressure
   - `cpu-only`: force CPU-only execution
3. Context:
   - Start with `-c 4096` or `-c 8192`
4. Threads:
   - Default to CPU core count unless constrained

## 9. Known Operational Considerations

1. Sharded GGUF files (`-00001-of-00010`) require complete shard set.
2. Large models (30B+) can exceed RAM/VRAM quickly.
3. Keep one known-good smaller model for validation and troubleshooting.

## 10. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial install and config SOP |
