# DOC-110: Dashboard Revision Log

## 1. Identification

- Document ID: `DOC-110`
- Version: `1.0.0`
- Effective Date: `2026-04-14`
- Status: `Approved for Use`
- Owner: `DnA AI Project Team`

## 2. Purpose

Track UI revisions for the local control-center dashboard using timestamped image evidence for each major stage/page.

## 3. Revision Stages and Artifacts

| Stage ID | Date | Page | Revision Goal | Image Artifact |
|---------|------|------|---------------|----------------|
| `stage-01-settings` | 2026-04-14 | Settings | Introduced profile selection, model activation toggles, purpose mapping, and quick terminal in a compact control page | `assets/dashboard-revisions/2026-04-14-stage-01-settings.png` |
| `stage-02-mission` | 2026-04-14 | Mission | Replaced long single dashboard with focused live mission page: KPIs, model/gate snapshots, and interconnection map | `assets/dashboard-revisions/2026-04-14-stage-02-mission.png` |
| `stage-03-terminal` | 2026-04-14 | Terminal | Added dedicated terminal page with presets, timeout control, and runtime output stream | `assets/dashboard-revisions/2026-04-14-stage-03-terminal.png` |

## 4. Stage Snapshots

### 4.1 Stage 01: Settings

![Stage 01 Settings](assets/dashboard-revisions/2026-04-14-stage-01-settings.png)

### 4.2 Stage 02: Mission

![Stage 02 Mission](assets/dashboard-revisions/2026-04-14-stage-02-mission.png)

### 4.3 Stage 03: Terminal

![Stage 03 Terminal](assets/dashboard-revisions/2026-04-14-stage-03-terminal.png)

## 5. Capture Method

Snapshots were captured from the live local control-center server using Microsoft Edge headless mode.

Command pattern:

```powershell
"C:\Program Files\Microsoft\Edge\Application\msedge.exe" `
  --headless `
  --disable-gpu `
  --window-size=1600,1000 `
  --virtual-time-budget=6000 `
  --screenshot="<output-file.png>" `
  "http://127.0.0.1:8090/<page>.html"
```

## 6. Notes

1. Edge headless emitted non-blocking task-manager fallback warnings during capture.
2. All three screenshots were generated successfully and stored under `documentation/assets/dashboard-revisions/`.

## 7. Revision History

| Version | Date       | Author | Change Summary |
|---------|------------|--------|----------------|
| 1.0.0   | 2026-04-14 | Team   | Initial dashboard revision log with captured Settings, Mission, and Terminal snapshots |
