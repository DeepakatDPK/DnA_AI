# Skill: Parallel Worktree Execution

## Objective

Enable multiple agents to work safely in parallel without branch collisions.

## Method

1. Create one branch/worktree per agent task.
2. Keep each task scope isolated.
3. Validate branch intent before merge.
4. Remove completed worktrees after integration.

## Outputs

1. Reproducible task isolation workflow.
2. Lower merge conflict risk.
