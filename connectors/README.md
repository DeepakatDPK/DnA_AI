# Connectors

This folder defines connector-ready ingestion metadata for future enterprise integrations.

## Files

- `registry/connector-registry.json`: source of truth for registered connectors.
- `schemas/ingestion-item.schema.json`: normalized ingestion record contract.

## Supported Connector Types

- `filesystem`
- `url-feed`
- `api`
- `webhook`

Runtime ingestion outputs are written to `runtime/ingestion/` and are not source-controlled.

## Python Control Plane

Use the Python entrypoint for connector lifecycle operations:

```powershell
python "D:\DnA AI\scripts\dna_ai.py" connector list
python "D:\DnA AI\scripts\dna_ai.py" connector ingest --connector-name documentation-files --max-files 12
python "D:\DnA AI\scripts\dna_ai.py" connector query --query "operator queue resume" --top-k 5
```
