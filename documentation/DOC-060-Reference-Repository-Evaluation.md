# DOC-060: Reference Repository Evaluation and Adoption Plan

## 1. Identification

- Document ID: `DOC-060`
- Version: `1.2.0`
- Effective Date: `2026-04-21`
- Status: `Approved for Use`

## 2. Purpose

Define which repositories in `D:\Referance\Git-Reff-main\Git-Reff-main\repos` should be adopted, piloted, tracked, or deferred for the `DnA AI` local LLM project.

## 3. Scope

Evaluation covers the original 30 repositories plus supplemental repositories currently present under:

- `D:\Referance\Git-Reff-main\Git-Reff-main\repos`

## 4. Evaluation Method

Each repository was assessed using:

1. README and top-level project structure review
2. Detected runtime stack and install surface (Python, Node, Rust, Go, Docker)
3. Fit to current project goals:
   - local LLM operation on Windows
   - multi-agent developer workflow
   - reproducible operations and documentation controls

Evidence artifacts generated in `D:\DnA AI`:

- `repo_scan_summary_v2.json`
- `repo_capability_matrix.csv`
- `repo_file_ext_summary.csv`
- `repo_clean_summary.csv`
- `repo_purpose_summary.csv`
- `repo_readme_extract.txt`

## 5. Recommended Shortlist

### 5.1 Priority 1 (Adopt Now)

| Repo | Why It Is Valuable for DnA AI | Decision |
|------|-------------------------------|----------|
| `19_max-sixty__worktrunk` | Best immediate productivity gain for parallel agent branches/worktrees; explicit Windows path via `winget` | Adopt now |
| `07_Aider-AI__aider` | Mature terminal coding agent with local-model compatibility | Adopt now |
| `01_anomalyco__opencode` | Open-source coding agent with Windows install options and provider-agnostic model support | Adopt now |
| `11_Yeachan-Heo__oh-my-codex` | Codex workflow accelerator with structured skills and team runtime options | Adopt now |
| `16_alirezarezvani__claude-skills` | Large cross-tool skill library that can also target Codex/Aider/OpenCode workflows | Adopt now (selective) |

### 5.2 Priority 2 (Pilot Next)

| Repo | Why It Is Valuable for DnA AI | Decision |
|------|-------------------------------|----------|
| `18_smtg-ai__claude-squad` | Multi-session agent orchestration; useful when running several assistants in parallel | Pilot in WSL2 |
| `23_onyx-dot-app__onyx` | Full internal AI application layer (RAG + agents + connectors) | Pilot after infra budget review |
| `26_lightpanda-io__browser` | Lightweight browser automation backend for agent workflows | Pilot for scraping/automation workloads |
| `08_langchain-ai__open-swe` | Framework for org-level internal coding agents (Slack/Linear/GitHub) | Pilot for future team automation |
| `21_openclaw__openclaw` | Local-first personal assistant platform with broad channel integrations | Pilot only if multi-channel assistant becomes a goal |

### 5.3 Reference and Learning Track

| Repo | Primary Use | Decision |
|------|-------------|----------|
| `27_affaan-m__everything-claude-code` | Workflow patterns and benchmark ideas | Reference |
| `28_shareAI-lab__learn-claude-code` | Harness engineering learning material | Reference |
| `30_cloudcommunity__Free-Certifications` | Team upskilling and certifications | Reference |
| `15_wshobson__agents` | Large Claude plugin marketplace patterns | Reference |
| `13_anthropics__claude-plugins-official` | Official plugin index reference | Reference |

## 6. Full Repository Decision Matrix

| Repo | Primary Category | Recommendation |
|------|------------------|----------------|
| `01_anomalyco__opencode` | Coding agent runtime | Adopt now |
| `02_openai__codex` | Coding agent runtime | Already in active use |
| `03_OpenHands__OpenHands` | Agent platform/SDK | Pilot later (heavy stack) |
| `04_cline__cline` | IDE coding assistant | Pilot if VS Code-first workflow is needed |
| `05_block__goose` | Local agent framework | Pilot later |
| `06_Kilo-Org__kilocode` | IDE/plugin coding agent | Pilot later |
| `07_Aider-AI__aider` | Terminal coding agent | Adopt now |
| `08_langchain-ai__open-swe` | Internal coding agent framework | Pilot next |
| `09_ultraworkers__claw-code-parity` | Experimental harness rewrite | Defer |
| `10_ultraworkers__claw-code` | Experimental harness rewrite | Defer |
| `11_Yeachan-Heo__oh-my-codex` | Codex workflow layer | Adopt now |
| `12_EveryInc__compound-engineering-plugin` | Plugin marketplace framework | Reference |
| `13_anthropics__claude-plugins-official` | Plugin catalog | Reference |
| `14_thedotmack__claude-mem` | Agent memory plugin | Pilot targeted use |
| `15_wshobson__agents` | Plugin/agent catalog | Reference |
| `16_alirezarezvani__claude-skills` | Skills/plugin library | Adopt now (selective) |
| `17_njbrake__agent-of-empires` | Session manager | Defer (Linux/macOS emphasis) |
| `18_smtg-ai__claude-squad` | Multi-agent terminal manager | Pilot in WSL2 |
| `19_max-sixty__worktrunk` | Git worktree manager | Adopt now |
| `20_jarrodwatts__claude-hud` | Agent telemetry HUD | Reference |
| `21_openclaw__openclaw` | Personal AI assistant platform | Pilot next (large scope) |
| `22_elder-plinius__G0DM0D3` | Multi-model chat UI (research-heavy) | Defer |
| `23_onyx-dot-app__onyx` | AI app layer (RAG/agents) | Pilot next |
| `24_msitarzewski__agency-agents` | Persona/agent prompt packs | Reference |
| `25_666ghj__MiroFish` | Prediction/simulation engine | Defer (domain mismatch) |
| `26_lightpanda-io__browser` | Headless browser engine | Pilot next |
| `27_affaan-m__everything-claude-code` | Guides and optimization playbook | Reference |
| `28_shareAI-lab__learn-claude-code` | Learning resource | Reference |
| `29_TauricResearch__TradingAgents` | Finance trading framework | Defer (domain mismatch) |
| `30_cloudcommunity__Free-Certifications` | Learning/certifications | Reference |

## 7. Adoption Roadmap (Recommended)

### Phase 1 (Immediate)

1. Adopt `worktrunk` for branch/worktree parallelism.
2. Add `aider` as a secondary coding-agent path beside existing tooling.
3. Install `opencode` as open-source fallback runtime.

### Phase 2 (Near-Term Pilot)

1. Pilot `claude-squad` in WSL2 for multi-session orchestration.
2. Pilot `lightpanda` for browser-heavy agent tasks.
3. Evaluate `onyx` in lite mode for internal RAG/chat needs.

### Phase 3 (Strategic)

1. Consider `open-swe` when Slack/Linear/GitHub automation is required.
2. Expand skills from `claude-skills` based on measured workflow gaps.

## 8. Constraints and Risk Notes

1. Some repos are Linux/macOS-first and require WSL2 for best results on Windows.
2. Multi-agent orchestration increases operational complexity; introduce in phases.
3. Large platforms (`Onyx`, `OpenHands`) should be piloted only with clear objective metrics.

## 9. Supplemental Evaluation (Post-Baseline Additions)

Additional repositories detected after the baseline 30-repo evaluation:

1. `deer-flow-main`
2. `hermes-agent-main`
3. `MiroFish-main`
4. `TradingAgents-main`
5. `the-book-of-secret-knowledge-master`
6. `epdjsmit__pico-claw` (fork of `sipeed/picoclaw`)

### 9.1 Supplemental Decisions

| Repo | Fit to DnA AI Goals | Recommendation |
|------|----------------------|----------------|
| `deer-flow-main` | Strong fit for super-agent harness patterns: subagents, memory middleware, skills registry, and sandbox orchestration | Pilot targeted patterns for P8 (do not adopt full stack yet) |
| `hermes-agent-main` | Strong fit for self-improving loop, skill evolution, memory/search, scheduling, and delegation patterns | Pilot in WSL2 for architecture extraction; avoid direct Windows-native dependency |
| `TradingAgents-main` | High fit for XAUUSD expansion: news analyst, risk debate teams, memory objects, and graph orchestration | Promote to active reference for trading/news-scaler evolution (selective module adoption) |
| `MiroFish-main` | Interesting swarm simulation concepts for scenario forecasting; overlaps existing `25_666ghj__MiroFish` snapshot | Reference only; keep one canonical copy to reduce maintenance noise |
| `the-book-of-secret-knowledge-master` | Broad curated knowledge list; low direct implementation value for current architecture | Learning/reference only |
| `epdjsmit__pico-claw` | Strong edge-agent efficiency patterns (Go single-binary runtime, very low memory footprint, fast boot). Useful for extracting lightweight agent runtime and deployment ideas | Reference + targeted pilot for edge/runtime optimization patterns; do not adopt as primary coding-agent runtime yet |

### 9.2 Duplicate and Canonicalization Notes

1. `MiroFish-main` and `25_666ghj__MiroFish` appear functionally duplicate in current local snapshot.
2. `TradingAgents-main` appears to be a newer/richer snapshot than `29_TauricResearch__TradingAgents` and should be treated as canonical for future reference work.
3. Keep one canonical folder per upstream project in future refresh cycles.
4. `epdjsmit__pico-claw` is a fork of `sipeed/picoclaw`; track upstream `sipeed/picoclaw` as canonical source and use fork only for branch-specific changes.

## 10. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-14 | Team   | Initial full evaluation of 30 reference repositories with adoption plan |
| 1.1.0   | 2026-04-14 | Team   | Added supplemental evaluation for newly added repositories and canonical duplicate guidance |
| 1.2.0   | 2026-04-21 | Team   | Added supplemental evaluation for `epdjsmit/pico-claw` with recommendation to pilot edge-efficiency patterns while tracking upstream canonical source |
