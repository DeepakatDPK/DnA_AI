const el = (id) => document.getElementById(id);

const state = {
  settings: null,
  status: null,
  selectedProfile: "interaction",
};

const TOKEN_STORAGE_KEY = "dna_control_center_token";

function getTokenValue() {
  return (el("terminalTokenInput")?.value || "").trim();
}

function terminalHeaders() {
  const headers = { "Content-Type": "application/json" };
  const token = getTokenValue();
  if (token) {
    headers["X-DNA-Token"] = token;
  }
  return headers;
}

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
  if (s.includes("live") || s.includes("active") || s.includes("pass") || s.includes("present")) cls = "badge-ok";
  if (s.includes("offline") || s.includes("inactive") || s.includes("lock") || s.includes("fail") || s.includes("down") || s.includes("disabled") || s.includes("missing")) cls = "badge-bad";
  return `<span class="badge ${cls}">${escapeHtml(status)}</span>`;
}

function fmtN(v, d = 0) {
  const n = Number(v || 0);
  if (Number.isNaN(n)) return "0";
  return n.toFixed(d);
}

function setSaveStatus(text) {
  el("saveStatus").textContent = text;
}

function setProjectActionStatus(text) {
  el("projectActionStatus").textContent = text;
}

async function fetchSettings() {
  const res = await fetch("/api/settings", { cache: "no-store" });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

async function fetchStatus() {
  const res = await fetch("/api/status", { cache: "no-store" });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

function renderProfiles(settings) {
  const cards = (settings.profiles || []).map((p) => {
    const active = p.id === state.selectedProfile ? "active" : "";
    return `
      <button class="profile-card ${active}" data-profile="${escapeHtml(p.id)}">
        <h3>${escapeHtml(p.name)}</h3>
        <p>${escapeHtml(p.description)}</p>
      </button>
    `;
  });

  el("profileCards").innerHTML = cards.join("");
  el("activeModeLabel").textContent = `active: ${state.selectedProfile}`;

  document.querySelectorAll(".profile-card").forEach((node) => {
    node.addEventListener("click", () => {
      state.selectedProfile = node.dataset.profile;
      renderProfiles(settings);
    });
  });
}

function renderHome(statusPayload, settings) {
  const env = statusPayload?.environment || {};
  const generatedAt = statusPayload?.generated_at || "--";
  el("homeHeartbeat").textContent = `last sync: ${generatedAt}`;

  const ports = Array.isArray(env.local_server_ports) && env.local_server_ports.length
    ? env.local_server_ports.join(", ")
    : "--";
  const aliases = Array.isArray(env.local_server_aliases) && env.local_server_aliases.length
    ? env.local_server_aliases.join(", ")
    : "--";

  const cards = [
    { title: "Project", valueHtml: badge(env.project_active ? "Active" : "Inactive") },
    { title: "Dashboard", valueHtml: badge(env.dashboard_active ? "Active" : "Offline") },
    { title: "Llama Env", valueHtml: badge(env.llama_environment_active ? "Active" : "Offline") },
    { title: "Agent Tools Env", valueHtml: badge(env.agent_tools_environment_active ? "Active" : "Offline") },
    { title: "Local LLM Server", valueHtml: badge(env.local_server_running ? "Live" : "Offline") },
    { title: "Live Models", valueHtml: `${fmtN(env.models_live_count, 0)} / ${fmtN(env.models_total_count, 0)}` },
    { title: "Server Ports", valueHtml: escapeHtml(ports) },
    { title: "Server Aliases", valueHtml: escapeHtml(aliases) },
    { title: "Profile", valueHtml: escapeHtml(settings?.active_profile || state.selectedProfile || "interaction") },
    { title: "Uptime", valueHtml: `${fmtN(env.dashboard_uptime_sec, 0)} sec` },
  ];

  el("homeStatusGrid").innerHTML = cards
    .map((card) => `
      <article class="kpi">
        <p class="kpi-title">${escapeHtml(card.title)}</p>
        <p class="kpi-value">${card.valueHtml}</p>
      </article>
    `)
    .join("");
}

function renderModels(settings) {
  const rows = (settings.models || []).map((m, idx) => {
    const options = (settings.purpose_options || []).map((o) => {
      const sel = o === m.purpose ? "selected" : "";
      return `<option value="${escapeHtml(o)}" ${sel}>${escapeHtml(o)}</option>`;
    }).join("");

    const storage = m.downloaded ? "Present" : "Missing";
    return `
      <tr data-index="${idx}" data-folder="${escapeHtml(m.folder)}" data-downloaded="${m.downloaded ? "true" : "false"}">
        <td>${escapeHtml(m.folder)}</td>
        <td><input type="checkbox" class="model-enabled" ${m.enabled ? "checked" : ""} /></td>
        <td>
          <select class="model-purpose">
            ${options}
          </select>
        </td>
        <td>${badge(m.status || "Offline")}</td>
        <td>${badge(storage)}</td>
        <td>${escapeHtml(String(m.gguf_files || 0))}</td>
        <td>${Number(m.size_gb || 0).toFixed(2)}</td>
      </tr>
    `;
  });

  el("modelTable").innerHTML = rows.join("");

  const enabledCount = (settings.models || []).filter((x) => x.enabled).length;
  const liveCount = (settings.models || []).filter((x) => String(x.status || "").toLowerCase() === "live").length;
  el("modelSummary").textContent = `${liveCount} live / ${enabledCount} enabled / ${(settings.models || []).length} total`;
}

function buildPayload() {
  const modelRows = [...document.querySelectorAll("#modelTable tr")].map((row) => {
    return {
      folder: row.dataset.folder,
      enabled: row.querySelector(".model-enabled").checked,
      purpose: row.querySelector(".model-purpose").value,
    };
  });

  return {
    active_profile: state.selectedProfile,
    models: modelRows,
    local_server_port: state.settings?.local_server_port || 8091,
    local_server_alias: state.settings?.local_server_alias || "local-llm",
    performance_profile: state.settings?.performance_profile || "dynamic-max",
    auto_start_local_server: state.settings?.auto_start_local_server !== false,
  };
}

async function saveSettings() {
  const payload = buildPayload();
  const res = await fetch("/api/settings", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);

  const out = await res.json();
  if (!out.ok) throw new Error(out.error || "save failed");

  state.settings = out.settings;
  state.selectedProfile = out.settings.active_profile;
  renderProfiles(state.settings);
  renderModels(state.settings);
  return out.settings;
}

async function refreshHome() {
  const [settings, status] = await Promise.all([fetchSettings(), fetchStatus()]);
  state.settings = settings;
  state.status = status;
  state.selectedProfile = settings.active_profile || "interaction";
  renderProfiles(settings);
  renderModels(settings);
  renderHome(status, settings);
}

async function callProjectAction(endpoint) {
  const payload = buildPayload();
  payload.active_profile = state.selectedProfile;

  const res = await fetch(endpoint, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);

  const out = await res.json();
  if (!out.ok) throw new Error(out.error || "project action failed");

  state.settings = out.settings || state.settings;
  if (state.settings) {
    state.selectedProfile = state.settings.active_profile || state.selectedProfile;
  }

  await refreshHome();
  return out;
}

function appendTerminal(text) {
  const node = el("terminalOutput");
  node.textContent += `\n${text}`;
  node.scrollTop = node.scrollHeight;
}

async function runTerminal(command) {
  if (!command || !command.trim()) return;
  appendTerminal(`\n> ${command}`);

  try {
    const res = await fetch("/api/terminal", {
      method: "POST",
      headers: terminalHeaders(),
      body: JSON.stringify({ command, timeout_sec: 25 }),
    });

    const out = await res.json();
    if (!res.ok || !out.ok) throw new Error(out.error || `HTTP ${res.status}`);
    const result = out.result || {};
    if (result.stdout) appendTerminal(result.stdout.trimEnd());
    if (result.stderr) appendTerminal(`[stderr]\n${result.stderr.trimEnd()}`);
    appendTerminal(`[exit=${result.exit_code}] [${result.duration_ms}ms]`);
  } catch (err) {
    appendTerminal(`[error] ${err.message}`);
  }
}

function wireTerminal() {
  const savedToken = localStorage.getItem(TOKEN_STORAGE_KEY);
  if (savedToken) {
    el("terminalTokenInput").value = savedToken;
  }

  el("terminalTokenInput").addEventListener("change", () => {
    const token = getTokenValue();
    if (token) {
      localStorage.setItem(TOKEN_STORAGE_KEY, token);
    } else {
      localStorage.removeItem(TOKEN_STORAGE_KEY);
    }
  });

  el("runCmdBtn").addEventListener("click", () => {
    const cmd = el("terminalInput").value;
    runTerminal(cmd);
  });

  el("terminalInput").addEventListener("keydown", (event) => {
    if (event.key === "Enter") {
      runTerminal(el("terminalInput").value);
    }
  });

  document.querySelectorAll(".chip[data-cmd]").forEach((chip) => {
    chip.addEventListener("click", () => {
      const cmd = chip.getAttribute("data-cmd") || "";
      el("terminalInput").value = cmd;
      runTerminal(cmd);
    });
  });
}

function wireActions() {
  el("homeRefreshBtn").addEventListener("click", async () => {
    setProjectActionStatus("Refreshing...");
    try {
      await refreshHome();
      setProjectActionStatus("Status refreshed.");
    } catch (err) {
      setProjectActionStatus(`Refresh failed: ${err.message}`);
    }
  });

  el("enableAllBtn").addEventListener("click", () => {
    document.querySelectorAll("#modelTable tr").forEach((row) => {
      if (row.dataset.downloaded === "true") {
        const box = row.querySelector(".model-enabled");
        if (box) {
          box.checked = true;
        }
      }
    });
  });

  el("disableAllBtn").addEventListener("click", () => {
    document.querySelectorAll(".model-enabled").forEach((box) => {
      box.checked = false;
    });
  });

  el("saveBtn").addEventListener("click", async () => {
    setSaveStatus("Saving...");
    try {
      await saveSettings();
      await refreshHome();
      setSaveStatus("Saved.");
    } catch (err) {
      setSaveStatus(`Save failed: ${err.message}`);
    }
  });

  el("activateProjectBtn").addEventListener("click", async () => {
    setProjectActionStatus("Activating full project...");
    try {
      await saveSettings();
      const out = await callProjectAction("/api/project/activate");
      if (out?.server?.ready) {
        setProjectActionStatus("Project activated. Local server is live.");
      } else if (out?.server?.error) {
        setProjectActionStatus(`Project active, server note: ${out.server.error}`);
      } else {
        setProjectActionStatus("Project activated.");
      }
    } catch (err) {
      setProjectActionStatus(`Activation failed: ${err.message}`);
    }
  });

  el("deactivateProjectBtn").addEventListener("click", async () => {
    setProjectActionStatus("Deactivating full project...");
    try {
      await callProjectAction("/api/project/deactivate");
      setProjectActionStatus("Project deactivated. Local server stopped.");
    } catch (err) {
      setProjectActionStatus(`Deactivation failed: ${err.message}`);
    }
  });

  el("openMissionBtn").addEventListener("click", () => {
    window.location.href = `/mission.html?profile=${encodeURIComponent(state.selectedProfile || "interaction")}`;
  });
}

async function init() {
  try {
    await refreshHome();
    wireActions();
    wireTerminal();
  } catch (err) {
    setProjectActionStatus(`Load failed: ${err.message}`);
    setSaveStatus(`Load failed: ${err.message}`);
  }
}

init();
