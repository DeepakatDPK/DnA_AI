const el = (id) => document.getElementById(id);

const state = {
  timer: null,
  refreshSec: 10,
  payload: null,
};

function escapeHtml(v) {
  if (v === null || v === undefined) return "";
  return String(v)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/\"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function badge(status) {
  const s = String(status || "unknown").toLowerCase();
  let cls = "badge-warn";
  if (s.includes("downloaded") || s.includes("complete") || s.includes("pass") || s.includes("active")) cls = "badge-ok";
  if (s.includes("lock") || s.includes("fail") || s.includes("down") || s.includes("disabled")) cls = "badge-bad";
  return `<span class="badge ${cls}">${escapeHtml(status)}</span>`;
}

function fmtN(v, d = 0) {
  const n = Number(v || 0);
  if (Number.isNaN(n)) return "0";
  return n.toFixed(d);
}

function profileFromPayload(data) {
  return data?.control?.active_profile || "interaction";
}

function activeModels(data) {
  const control = data?.control?.models || [];
  const modelItems = data?.models?.items || [];
  const modelMap = new Map(modelItems.map((m) => [m.folder, m]));

  return control
    .filter((m) => m.enabled)
    .map((m) => {
      const info = modelMap.get(m.folder) || {};
      return {
        folder: m.folder,
        purpose: m.purpose,
        status: info.status || "Unknown",
      };
    });
}

function renderKpis(data) {
  const cards = [
    { title: "Profile", value: profileFromPayload(data) },
    { title: "Operator", value: data?.operator_mode || "-" },
    { title: "Branch", value: data?.git?.branch || "-" },
    { title: "Commit", value: data?.git?.commit || "-" },
    { title: "Jobs", value: `${data?.jobs?.completed || 0}/${data?.jobs?.total || 0}` },
    { title: "Token Red", value: `${fmtN(data?.jobs?.avg_token_reduction_pct, 2)}%` },
    { title: "Bridges", value: String(data?.mesh?.bridge_count || 0) },
    { title: "Models Active", value: String(activeModels(data).length) },
  ];

  el("kpiGrid").innerHTML = cards
    .map((c) => `
      <article class="kpi">
        <p class="kpi-title">${escapeHtml(c.title)}</p>
        <p class="kpi-value">${escapeHtml(c.value)}</p>
      </article>
    `)
    .join("");
}

function renderActiveModels(data) {
  const rows = activeModels(data);
  el("activeModelCount").textContent = `${rows.length} active`;

  if (!rows.length) {
    el("activeModelTable").innerHTML = `<tr><td colspan="3">No active models in settings.</td></tr>`;
    return;
  }

  el("activeModelTable").innerHTML = rows
    .map((r) => `
      <tr>
        <td>${escapeHtml(r.folder)}</td>
        <td>${escapeHtml(r.purpose)}</td>
        <td>${badge(r.status)}</td>
      </tr>
    `)
    .join("");
}

function renderGates(data) {
  const gates = data?.trading?.gates || [];
  el("gateCount").textContent = `${gates.length} gates`;
  if (!gates.length) {
    el("gateTable").innerHTML = `<tr><td colspan="2">No gate data.</td></tr>`;
    return;
  }

  el("gateTable").innerHTML = gates
    .map((g) => `
      <tr>
        <td>${escapeHtml(g.id || "")}</td>
        <td>${badge(g.status || "")}</td>
      </tr>
    `)
    .join("");
}

function renderJobs(data) {
  const rows = (data?.jobs?.recent || []).slice(0, 8);
  el("jobCount").textContent = `${rows.length} recent`;
  if (!rows.length) {
    el("jobTable").innerHTML = `<tr><td colspan="3">No jobs.</td></tr>`;
    return;
  }

  el("jobTable").innerHTML = rows
    .map((r) => `
      <tr>
        <td title="${escapeHtml(r.job_id)}">${escapeHtml(String(r.job_id || "").slice(0, 24))}</td>
        <td>${r.review_approved ? badge("Pass") : badge("Pending")}</td>
        <td>${fmtN(r.token_reduction_pct, 2)}%</td>
      </tr>
    `)
    .join("");
}

function renderRepairs(data) {
  const rows = (data?.mesh?.recent_repairs || []).slice(-8).reverse();
  el("repairCount").textContent = `${rows.length} rows`;
  if (!rows.length) {
    el("repairTable").innerHTML = `<tr><td colspan="3">No repairs.</td></tr>`;
    return;
  }

  el("repairTable").innerHTML = rows
    .map((r) => `
      <tr>
        <td>${escapeHtml(r.timestamp || "")}</td>
        <td title="${escapeHtml(r.job_id || "")}">${escapeHtml(String(r.job_id || "").slice(0, 20))}</td>
        <td>${badge(r.status || "")}</td>
      </tr>
    `)
    .join("");
}

function drawMap(profile) {
  const svg = el("meshMap");

  const nodes = [
    { id: "ui", label: "UI", x: 70, y: 180 },
    { id: "core", label: "Core", x: 220, y: 180 },
    { id: "planner", label: "Planner", x: 370, y: 90 },
    { id: "executor", label: "Executor", x: 520, y: 90 },
    { id: "reviewer", label: "Reviewer", x: 670, y: 90 },
    { id: "memory", label: "Memory", x: 370, y: 270 },
    { id: "tools", label: "Tools", x: 520, y: 270 },
    { id: "trading", label: "Trading", x: 670, y: 270 },
    { id: "govern", label: "Govern", x: 840, y: 180 },
  ];

  const edges = [
    ["ui", "core"],
    ["core", "planner"],
    ["planner", "executor"],
    ["executor", "reviewer"],
    ["planner", "memory"],
    ["executor", "tools"],
    ["reviewer", "govern"],
    ["memory", "tools"],
    ["tools", "trading"],
    ["trading", "govern"],
  ];

  const modeActive = {
    interaction: ["ui", "core", "planner", "executor", "reviewer", "memory"],
    research: ["ui", "core", "planner", "memory", "tools", "reviewer", "govern"],
    trading: ["ui", "core", "planner", "tools", "trading", "govern", "memory"],
  };

  const activeSet = new Set(modeActive[profile] || modeActive.interaction);

  const nodeMap = new Map(nodes.map((n) => [n.id, n]));
  const edgeSvg = edges.map(([a, b]) => {
    const na = nodeMap.get(a);
    const nb = nodeMap.get(b);
    const active = activeSet.has(a) && activeSet.has(b);
    return `<line class="mesh-edge ${active ? "active" : ""}" x1="${na.x}" y1="${na.y}" x2="${nb.x}" y2="${nb.y}" />`;
  }).join("");

  const nodeSvg = nodes.map((n) => {
    const active = activeSet.has(n.id);
    return `
      <g>
        <circle class="mesh-node ${active ? "active" : ""}" cx="${n.x}" cy="${n.y}" r="24"></circle>
        <text class="mesh-label" x="${n.x}" y="${n.y + 4}" text-anchor="middle">${n.label}</text>
      </g>
    `;
  }).join("");

  svg.innerHTML = `${edgeSvg}${nodeSvg}`;
}

function render(data) {
  state.payload = data;
  const profile = profileFromPayload(data);
  el("profileBadge").textContent = `profile: ${profile}`;
  el("mapMode").textContent = `mode: ${profile}`;

  renderKpis(data);
  renderActiveModels(data);
  renderGates(data);
  renderJobs(data);
  renderRepairs(data);
  drawMap(profile);
}

function setSync(ok, text) {
  const node = el("syncStatus");
  node.textContent = text;
  node.classList.toggle("badge-ok", ok);
  node.classList.toggle("badge-bad", !ok);
}

async function loadStatus() {
  try {
    const res = await fetch("/api/status", { cache: "no-store" });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = await res.json();
    render(data);
    setSync(true, "Connected");
  } catch (err) {
    setSync(false, `Offline: ${err.message}`);
  }
}

function setAutoRefresh(sec) {
  const n = Number(sec);
  state.refreshSec = n;

  if (state.timer) {
    clearInterval(state.timer);
    state.timer = null;
  }

  if (n > 0) {
    state.timer = setInterval(loadStatus, n * 1000);
  }
}

function wireControls() {
  el("refreshBtn").addEventListener("click", loadStatus);
  el("refreshSelect").addEventListener("change", (e) => setAutoRefresh(e.target.value));
}

function init() {
  wireControls();
  setAutoRefresh(el("refreshSelect").value);
  loadStatus();
}

init();
