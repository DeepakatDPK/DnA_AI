# Multi-Agent Orchestrator (Phase 1)

This folder contains the Phase 1 local orchestrator skeleton for three roles:

1. planner
2. executor
3. reviewer

Run from project root:

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Create a script that validates model paths." `
  -Mode simulate
```

Local-server mode (requires llama-server running):

```powershell
powershell -ExecutionPolicy Bypass -File "D:\DnA AI\scripts\run-multi-agent-task.ps1" `
  -Task "Review this repository setup." `
  -Mode local-server `
  -ApiBaseUrl "http://127.0.0.1:8080/v1" `
  -ModelAlias "local-llm"
```

Outputs are saved under:

- `D:\DnA AI\runtime\jobs\<job-id>\`
