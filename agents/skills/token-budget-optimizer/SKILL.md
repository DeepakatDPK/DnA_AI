# Skill: Token Budget Optimizer

## Objective

Reduce prompt/context token usage while preserving decision quality.

## Method

1. Track approximate token counts per stage.
2. Replace full outputs with compressed summaries for downstream roles.
3. Reuse retrieved memory context instead of replaying full history.
4. Enforce stage-level token reduction targets.

## Outputs

1. Per-job token metrics.
2. Reduction percentage against naive baseline.
