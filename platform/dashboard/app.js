const el = (id) => document.getElementById(id);

const state = {
  timer: null,
  refreshSec: 10,
};

function escapeHtml(value) {
  if (value === null || value === undefined) {
    return "";
  }
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/\"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function fmtNumber(value, digits = 0) {
  if (value === null || value === undefined || Number.isNaN(Number(value))) {
    return "0";
  }
  return Number(value).toFixed(digits);
}

function fmtPct(value) {
  return `${fmtNumber(value, 2)}%`;
}

function shortText(value, max = 58) {
  const text = String(value || "").trim();
  if (text.length <= max) {
    return text;
  }
  return `${text.slice(0, max - 1)}...`;
}

function statusBadge(status) {
  const raw = String(status || "Unknown");
  const normalized = raw.toLowerCase();
  let klass = "badge-warn";

  if (normalized.includes("complete") || normalized.includes("pass") || normalized.includes("downloaded") || normalized === "success") {
    klass = "badge-ok";
  } else if (normalized.includes("lock") || normalized.includes("fail") || normalized.includes("error") || normalized.includes("down") || normalized.includes("offline") || normalized.includes("inactive")) {
    klass = "badge-bad";
  }

  return `<span class="badge ${klass}">${escapeHtml(raw)}</span>`;
}

function renderKpis(data) {
  const gates = Array.isArray(data?.trading?.gates) ? data.trading.gates : [];
  const gateD = gates.find((g) => String(g.id || "").toLowerCase().includes("gate d"));

  const cards = [
    { title: "Git Branch", value: data?.git?.branch || "-" },
    { title: "Commit", value: data?.git?.commit || "-" },
    { title: "Operator Mode", value: data?.operator_mode || "-" },
    { title: "Persona", value: data?.persona || "-" },
    { title: "Jobs Completed", value: `${data?.jobs?.completed || 0} / ${data?.jobs?.total || 0}` },
    { title: "Avg Token Reduction", value: fmtPct(data?.jobs?.avg_token_reduction_pct || 0) },
    { title: "Gate D", value: gateD ? String(gateD.status || "Unknown") : "Unknown" },
    { title: "Models Downloaded", value: `${data?.models?.totals?.downloaded || 0} / ${data?.models?.totals?.folders || 0}` },
  ];

  el("kpis").innerHTML = cards
    .map((card) => `
      <article class="kpi">
        <p class="kpi-title">${escapeHtml(card.title)}</p>
        <p class="kpi-value">${escapeHtml(card.value)}</p>
      </article>
    `)
    .join("");
}

function renderPhaseTable(phases) {
  const rows = Array.isArray(phases) ? phases : [];
  if (!rows.length) {
    el("phaseTable").innerHTML = `<tr><td colspan="4">No phase data found.</td></tr>`;
    return;
  }

  el("phaseTable").innerHTML = rows
    .map((row) => `
      <tr>
        <td>${escapeHtml(row.phase)}</td>
        <td>${statusBadge(row.status)}</td>
        <td>${escapeHtml(row.date)}</td>
        <td title="${escapeHtml(row.notes)}">${escapeHtml(shortText(row.notes, 90))}</td>
      </tr>
    `)
    .join("");
}

function renderJobTable(jobs) {
  const rows = Array.isArray(jobs?.recent) ? jobs.recent : [];
  el("jobSummary").textContent = `${jobs?.completed || 0} complete / ${jobs?.total || 0} total`;

  if (!rows.length) {
    el("jobTable").innerHTML = `<tr><td colspan="5">No recent job summaries.</td></tr>`;
    return;
  }

  el("jobTable").innerHTML = rows
    .map((row) => `
      <tr>
        <td title="${escapeHtml(row.job_id)}">${escapeHtml(shortText(row.job_id, 26))}</td>
        <td>${escapeHtml(row.persona || "-")}</td>
        <td>${row.review_approved ? statusBadge("Pass") : statusBadge("Pending")}</td>
        <td>${fmtPct(row.token_reduction_pct || 0)}</td>
        <td>${escapeHtml(String(row.repair_cycles || 0))}</td>
      </tr>
    `)
    .join("");
}

function renderBridgeTable(mesh) {
  const rows = Array.isArray(mesh?.top_bridges) ? mesh.top_bridges : [];
  el("bridgeCount").textContent = `${mesh?.bridge_count || 0} bridges`;

  if (!rows.length) {
    el("bridgeTable").innerHTML = `<tr><td colspan="4">No bridge data available yet.</td></tr>`;
    return;
  }

  el("bridgeTable").innerHTML = rows
    .map((row) => {
      const weight = Number(row.weight || 0);
      const width = Math.max(3, Math.min(100, weight * 100));
      return `
        <tr>
          <td title="${escapeHtml(row.bridge_id)}">${escapeHtml(shortText(row.bridge_id, 36))}</td>
          <td class="weight-cell">
            <span>${fmtNumber(weight, 3)}</span>
            <div class="weight-bar"><div class="weight-fill" style="width:${width}%"></div></div>
          </td>
          <td>${escapeHtml(String(row.sample_count || 0))}</td>
          <td>${row.disabled ? statusBadge("Disabled") : statusBadge("Active")}</td>
        </tr>
      `;
    })
    .join("");
}

function renderModelTable(models) {
  const rows = Array.isArray(models?.items) ? models.items : [];
  const totals = models?.totals || {};
  el("modelSummary").textContent = `${totals.folders || 0} folders | ${totals.gguf_files || 0} GGUF | ${fmtNumber(totals.total_size_gb || 0, 2)} GB`;

  if (!rows.length) {
    el("modelTable").innerHTML = `<tr><td colspan="5">No model folders found.</td></tr>`;
    return;
  }

  el("modelTable").innerHTML = rows
    .map((row) => `
      <tr>
        <td>${escapeHtml(row.folder)}</td>
        <td>${statusBadge(row.status)}</td>
        <td title="${escapeHtml(row.capability || "")}">${escapeHtml(shortText(row.capability || "-", 32))}</td>
        <td>${escapeHtml(String(row.gguf_files || 0))}</td>
        <td>${fmtNumber(row.size_gb || 0, 2)}</td>
      </tr>
    `)
    .join("");
}

function renderGateTable(trading) {
  const gates = Array.isArray(trading?.gates) ? trading.gates : [];
  const state = trading?.state || {};
  el("tradeSummary").textContent = `Equity ${fmtNumber(state.equity || 0, 2)} | Orders ${state.total_orders || 0}`;

  if (!gates.length) {
    el("gateTable").innerHTML = `<tr><td colspan="3">No gate data found.</td></tr>`;
    return;
  }

  el("gateTable").innerHTML = gates
    .map((g) => `
      <tr>
        <td>${escapeHtml(g.id || "")}</td>
        <td>${statusBadge(g.status || "Unknown")}</td>
        <td>${escapeHtml(g.updated_at || "")}</td>
      </tr>
    `)
    .join("");
}

function renderRepairTable(mesh) {
  const rows = Array.isArray(mesh?.recent_repairs) ? mesh.recent_repairs : [];
  if (!rows.length) {
    el("repairTable").innerHTML = `<tr><td colspan="4">No repair history available.</td></tr>`;
    return;
  }

  el("repairTable").innerHTML = rows
    .reverse()
    .map((r) => `
      <tr>
        <td>${escapeHtml(r.timestamp || "")}</td>
        <td title="${escapeHtml(r.job_id || "")}">${escapeHtml(shortText(r.job_id || "", 24))}</td>
        <td>${escapeHtml(String(r.cycle || 0))}</td>
        <td>${statusBadge(r.status || "-")}</td>
      </tr>
    `)
    .join("");
}

function renderTradeTable(trading) {
  const rows = Array.isArray(trading?.recent_trades) ? trading.recent_trades : [];
  if (!rows.length) {
    el("tradeTable").innerHTML = `<tr><td colspan="5">No trade audit records found.</td></tr>`;
    return;
  }

  el("tradeTable").innerHTML = rows
    .reverse()
    .map((t) => `
      <tr>
        <td>${escapeHtml(t.timestamp || "")}</td>
        <td>${escapeHtml(t.mode || "")}</td>
        <td>${escapeHtml(t.persona || "-")}</td>
        <td>${escapeHtml(t.action || "")}</td>
        <td>${statusBadge(t.outcome || "")}</td>
      </tr>
    `)
    .join("");
}

function render(data) {
  renderKpis(data);
  renderPhaseTable(data.phases);
  renderJobTable(data.jobs || {});
  renderBridgeTable(data.mesh || {});
  renderModelTable(data.models || {});
  renderGateTable(data.trading || {});
  renderRepairTable(data.mesh || {});
  renderTradeTable(data.trading || {});

  el("lastUpdated").textContent = data.generated_at || "--";
  el("repoLine").textContent = `${data.git?.remote || ""} | ${data.git?.branch || ""}@${data.git?.commit || ""}`;
}

function setSync(ok, message) {
  const node = el("syncStatus");
  node.textContent = message;
  node.classList.toggle("sync-ok", ok);
  node.classList.toggle("sync-bad", !ok);
}

async function loadStatus() {
  try {
    const response = await fetch("/api/status", { cache: "no-store" });
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}`);
    }
    const data = await response.json();
    render(data);
    setSync(true, "Connected");
  } catch (error) {
    setSync(false, `Disconnected: ${error.message}`);
  }
}

function setAutoRefresh(seconds) {
  state.refreshSec = Number(seconds);
  if (state.timer) {
    clearInterval(state.timer);
    state.timer = null;
  }

  if (state.refreshSec > 0) {
    state.timer = setInterval(loadStatus, state.refreshSec * 1000);
  }
}

function init() {
  el("refreshBtn").addEventListener("click", () => {
    loadStatus();
  });

  el("refreshSelect").addEventListener("change", (event) => {
    setAutoRefresh(event.target.value);
  });

  setAutoRefresh(el("refreshSelect").value);
  loadStatus();
}

init();
