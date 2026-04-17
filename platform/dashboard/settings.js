const el = (id) => document.getElementById(id);

const state = {
  settings: null,
  status: null,
  selectedProfile: "interaction",
  selectedActivity: "interaction-session",
  autoRefreshMs: 7000,
  autoTimer: null,
  busy: false,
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
  const policies = Array.isArray(settings.mode_policies) ? settings.mode_policies : [];
  const policyMap = new Map(policies.map((p) => [String(p.profile_id || "").toLowerCase(), p]));

  const cards = (settings.profiles || []).map((p) => {
    const active = p.id === state.selectedProfile ? "active" : "";
    const policy = policyMap.get(String(p.id || "").toLowerCase());
    const purposeLine = policy?.allowed_purposes?.length
      ? `purposes: ${policy.allowed_purposes.join(", ")}`
      : "purposes: default";
    const maxLine = `live models: ${policy?.max_live_models || 1}`;
    return `
      <button class="profile-card ${active}" data-profile="${escapeHtml(p.id)}">
        <h3>${escapeHtml(p.name)}</h3>
        <p>${escapeHtml(p.description)}</p>
        <p class="hint">${escapeHtml(maxLine)} | ${escapeHtml(purposeLine)}</p>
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

function renderLaunchActivities(settings) {
  const activities = Array.isArray(settings.launch_activities) ? settings.launch_activities : [];
  const selected = state.selectedActivity || settings.selected_activity || "";

  const options = activities
    .map((a) => {
      const sel = String(a.id || "") === String(selected) ? "selected" : "";
      return `<option value="${escapeHtml(a.id)}" ${sel}>${escapeHtml(a.name)} (${escapeHtml(a.profile_id)})</option>`;
    })
    .join("");

  const select = el("launchActivitySelect");
  if (!select) {
    return;
  }

  select.innerHTML = options;
  if (!select.value && activities.length) {
    select.value = String(activities[0].id || "");
  }
  state.selectedActivity = select.value || state.selectedActivity;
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
    { title: "Activity", valueHtml: escapeHtml(settings?.selected_activity || env.selected_activity || state.selectedActivity || "--") },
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

function applyLiveStatusToModelTable(statusPayload) {
  const rows = [...document.querySelectorAll("#modelTable tr")];
  if (!rows.length) {
    return;
  }

  const modelItems = Array.isArray(statusPayload?.models?.items) ? statusPayload.models.items : [];
  const modelMap = new Map(modelItems.map((m) => [String(m.folder || "").toLowerCase(), m]));

  let liveCount = 0;
  let enabledCount = 0;

  rows.forEach((row) => {
    const folder = String(row.dataset.folder || "");
    const key = folder.toLowerCase();
    const item = modelMap.get(key);

    const status = item?.status || "Offline";
    const downloaded = (Number(item?.gguf_files || 0) > 0) || String(item?.availability_status || "").toLowerCase() === "downloaded";
    const storage = downloaded ? "Present" : "Missing";

    const statusCell = row.children[3];
    const storageCell = row.children[4];
    if (statusCell) {
      statusCell.innerHTML = badge(status);
    }
    if (storageCell) {
      storageCell.innerHTML = badge(storage);
    }

    row.dataset.downloaded = downloaded ? "true" : "false";
    if (String(status).toLowerCase() === "live") {
      liveCount += 1;
    }

    const enabled = row.querySelector(".model-enabled")?.checked === true;
    if (enabled) {
      enabledCount += 1;
    }
  });

  el("modelSummary").textContent = `${liveCount} live / ${enabledCount} enabled / ${rows.length} total`;
}

function buildPayload() {
  const activitySelect = el("launchActivitySelect");
  const selectedActivity = activitySelect?.value || state.selectedActivity || state.settings?.selected_activity || "interaction-session";

  const modelRows = [...document.querySelectorAll("#modelTable tr")].map((row) => {
    return {
      folder: row.dataset.folder,
      enabled: row.querySelector(".model-enabled").checked,
      purpose: row.querySelector(".model-purpose").value,
    };
  });

  return {
    active_profile: state.selectedProfile,
    selected_activity: selectedActivity,
    models: modelRows,
    local_server_port: state.settings?.local_server_port || 8091,
    local_server_base_port: state.settings?.local_server_base_port || state.settings?.local_server_port || 8091,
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
  state.selectedActivity = out.settings.selected_activity || state.selectedActivity;
  renderProfiles(state.settings);
  renderLaunchActivities(state.settings);
  renderModels(state.settings);
  return out.settings;
}

async function refreshHome() {
  const [settings, status] = await Promise.all([fetchSettings(), fetchStatus()]);
  state.settings = settings;
  state.status = status;
  state.selectedProfile = settings.active_profile || "interaction";
  state.selectedActivity = settings.selected_activity || state.selectedActivity || "interaction-session";
  renderProfiles(settings);
  renderLaunchActivities(settings);
  renderModels(settings);
  renderHome(status, settings);
}

async function refreshLiveStatusOnly() {
  const status = await fetchStatus();
  state.status = status;
  renderHome(status, state.settings || status.control || {});
  applyLiveStatusToModelTable(status);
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
    state.selectedActivity = state.settings.selected_activity || state.selectedActivity;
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
  el("launchActivitySelect")?.addEventListener("change", (event) => {
    state.selectedActivity = event.target.value;
    const activities = Array.isArray(state.settings?.launch_activities) ? state.settings.launch_activities : [];
    const picked = activities.find((a) => String(a.id || "") === String(state.selectedActivity));
    if (picked?.profile_id) {
      state.selectedProfile = String(picked.profile_id);
      renderProfiles(state.settings || { profiles: [] });
    }
  });

  el("homeRefreshBtn").addEventListener("click", async () => {
    setProjectActionStatus("Refreshing...");
    state.busy = true;
    try {
      await refreshHome();
      setProjectActionStatus("Status refreshed.");
    } catch (err) {
      setProjectActionStatus(`Refresh failed: ${err.message}`);
    } finally {
      state.busy = false;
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
    state.busy = true;
    try {
      await saveSettings();
      await refreshHome();
      setSaveStatus("Saved.");
    } catch (err) {
      setSaveStatus(`Save failed: ${err.message}`);
    } finally {
      state.busy = false;
    }
  });

  el("launchActivityBtn").addEventListener("click", async () => {
    setProjectActionStatus("Launching selected activity...");
    state.busy = true;
    try {
      await saveSettings();
      const payload = buildPayload();
      payload.activity_id = state.selectedActivity;
      const res = await fetch("/api/project/launch-activity", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const out = await res.json();
      if (!out.ok) throw new Error(out.error || "launch activity failed");

      await refreshHome();
      const launchedName = out?.launched_activity?.name || state.selectedActivity || "activity";
      if (out?.server?.ready_count > 0) {
        setProjectActionStatus(`${launchedName} launched with ${out.server.ready_count} live model(s).`);
      } else if (out?.server?.error) {
        setProjectActionStatus(`${launchedName} launched with warnings: ${out.server.error}`);
      } else {
        setProjectActionStatus(`${launchedName} launch request completed.`);
      }
    } catch (err) {
      setProjectActionStatus(`Launch failed: ${err.message}`);
    } finally {
      state.busy = false;
    }
  });

  el("activateProjectBtn").addEventListener("click", async () => {
    setProjectActionStatus("Activating full project...");
    state.busy = true;
    try {
      await saveSettings();
      const out = await callProjectAction("/api/project/activate");
      if (out?.server?.ready_count > 0) {
        setProjectActionStatus(`Project activated with ${out.server.ready_count} live model(s).`);
      } else if (out?.server?.error) {
        setProjectActionStatus(`Project active, server note: ${out.server.error}`);
      } else {
        setProjectActionStatus("Project activated.");
      }
    } catch (err) {
      setProjectActionStatus(`Activation failed: ${err.message}`);
    } finally {
      state.busy = false;
    }
  });

  el("deactivateProjectBtn").addEventListener("click", async () => {
    setProjectActionStatus("Deactivating full project...");
    state.busy = true;
    try {
      await callProjectAction("/api/project/deactivate");
      setProjectActionStatus("Project deactivated. Local server stopped.");
    } catch (err) {
      setProjectActionStatus(`Deactivation failed: ${err.message}`);
    } finally {
      state.busy = false;
    }
  });

  el("terminateProjectBtn").addEventListener("click", async () => {
    const confirmTerminate = window.confirm(
      "Terminate project runtime now? This will deactivate mission, stop local servers, and disable all model toggles."
    );
    if (!confirmTerminate) {
      return;
    }

    setProjectActionStatus("Terminating project runtime...");
    state.busy = true;
    try {
      await callProjectAction("/api/project/terminate");
      setProjectActionStatus("Project runtime terminated. All model toggles set to disabled.");
    } catch (err) {
      setProjectActionStatus(`Termination failed: ${err.message}`);
    } finally {
      state.busy = false;
    }
  });

  el("openMissionBtn").addEventListener("click", () => {
    window.location.href = `/mission.html?profile=${encodeURIComponent(state.selectedProfile || "interaction")}`;
  });
}

function startAutoRefresh() {
  if (state.autoTimer) {
    clearInterval(state.autoTimer);
    state.autoTimer = null;
  }

  state.autoTimer = setInterval(async () => {
    if (state.busy) {
      return;
    }
    try {
      await refreshLiveStatusOnly();
    } catch (err) {
      el("homeHeartbeat").textContent = `live sync issue: ${err.message}`;
    }
  }, state.autoRefreshMs);
}

async function init() {
  try {
    await refreshHome();
    wireActions();
    wireTerminal();
    startAutoRefresh();
    setProjectActionStatus("Live sync enabled (7s). You can still use manual refresh anytime.");
  } catch (err) {
    setProjectActionStatus(`Load failed: ${err.message}`);
    setSaveStatus(`Load failed: ${err.message}`);
  }
}

init();
