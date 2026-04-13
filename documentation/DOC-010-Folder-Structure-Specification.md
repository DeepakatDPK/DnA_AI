# DOC-010: Folder Structure Specification

## 1. Identification

- Document ID: `DOC-010`
- Version: `1.0.0`
- Effective Date: `2026-04-13`
- Status: `Approved for Use`

## 2. Purpose

Define the standard and controlled folder structure for the local LLM workspace.

## 3. Root Path

- Project root: `D:\DnA AI`

## 4. Required Structure

```text
D:\DnA AI
├─ Open-llama.cpp-Terminal.cmd
├─ Open llama.cpp Terminal.lnk
├─ README.md
├─ documentation\
│  ├─ README.md
│  ├─ DOC-001-Document-Control.md
│  ├─ DOC-010-Folder-Structure-Specification.md
│  ├─ DOC-020-Installation-and-Configuration-llama.cpp.md
│  ├─ DOC-030-Operations-Runbook.md
│  ├─ DOC-040-Integrations-and-Any-Location-Access.md
│  └─ DOC-050-Change-Management.md
├─ llama.cpp\
│  └─ bin\
│     ├─ llama-cli.exe
│     ├─ llama-server.exe
│     ├─ llama-bench.exe
│     ├─ llama-quantize.exe
│     ├─ (required ggml/llama DLL files)
│     └─ (other llama.cpp utility executables)
├─ Models\
│  ├─ README.md
│  ├─ WideSeek-R1-4b.Q5_K_M\
│  │  └─ WideSeek-R1-4b.Q5_K_M.gguf
│  ├─ DeepSeek-R1-Q5_K_M\
│  │  ├─ DeepSeek-R1-Q5_K_M-00001-of-00010.gguf
│  │  └─ DeepSeek-R1-Q5_K_M-00002-of-00010.gguf
│  └─ Qwen3-Coder-30B-A3B-Instruct-Q5_K_M\
│     └─ Qwen3-Coder-30B-A3B-Instruct-Q5_K_M.gguf
└─ scripts\
   ├─ find-gguf-model.ps1
   ├─ open-llama-shell.ps1
   ├─ set-llama-env.ps1
   ├─ run-local-chat.ps1
   └─ start-local-server.ps1
```

## 5. Structural Rules

1. `documentation\` is mandatory and contains controlled docs only.
2. `llama.cpp\bin\` must contain executable and DLL runtime set.
3. `Models\` must contain model files (`.gguf`) arranged by model folder.
4. `Models\README.md` must maintain status/capability inventory.
5. `scripts\` must contain operational scripts only.
6. Root README must always link current document set.

## 6. Naming Conventions

- Directories: `PascalCase` or product name with symbols preserved from upstream model naming.
- Docs: `DOC-XXX-Descriptive-Name.md`
- Scripts: `verb-object.ps1`

## 7. Conformance Check

A project state is considered conformant when:

- All required folders exist.
- At least one runnable `.gguf` model is present.
- `llama-cli.exe` and `llama-server.exe` are available in `llama.cpp\bin`.
- All referenced docs exist and are internally consistent.

## 8. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-13 | Team   | Initial folder structure specification |
