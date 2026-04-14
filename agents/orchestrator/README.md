# Multi-Agent Orchestrator (Phase 1)

This folder contains the local orchestrator for three core roles:

1. planner
2. executor
3. reviewer

Phase 2 additions:

1. Memory retrieval from `memory\long_term\episodic-memory.jsonl`
2. Summary checkpoints for planner/executor/reviewer
3. Token metrics per run (`token-metrics.json`)

Phase 3 additions:

1. Autonomous tool calls via policy router (`invoke-tool-router.ps1`)
2. Browser observations added to role prompts
3. Per-call tool audit logs in `runtime\logs\tool-calls.jsonl`

Phase 8 design additions:

1. Multi-model role routing policy in `agents\orchestrator\multi-model-neural-mesh-policy.json`
2. Neural bridge mesh controls for dynamic role-to-role routing links
3. Bounded self-repair and self-evolution controls with deterministic veto priority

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

Memory is updated after each run:

- `D:\DnA AI\memory\long_term\episodic-memory.jsonl`
- `D:\DnA AI\memory\short_term\recent-context.json`
