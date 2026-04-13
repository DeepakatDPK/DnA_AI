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
