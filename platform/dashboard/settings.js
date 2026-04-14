const el = (id) => document.getElementById(id);

const state = {
  settings: null,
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
  if (s.includes("downloaded") || s.includes("complete") || s.includes("pass")) cls = "badge-ok";
  if (s.includes("lock") || s.includes("fail") || s.includes("down")) cls = "badge-bad";
  return `<span class="badge ${cls}">${escapeHtml(status)}</span>`;
}

async function fetchSettings() {
  const res = await fetch("/api/settings", { cache: "no-store" });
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

function renderModels(settings) {
  const rows = (settings.models || []).map((m, idx) => {
    const options = (settings.purpose_options || []).map((o) => {
      const sel = o === m.purpose ? "selected" : "";
      return `<option value="${escapeHtml(o)}" ${sel}>${escapeHtml(o)}</option>`;
    }).join("");

    return `
      <tr data-index="${idx}" data-folder="${escapeHtml(m.folder)}">
        <td>${escapeHtml(m.folder)}</td>
        <td><input type="checkbox" class="model-enabled" ${m.enabled ? "checked" : ""} /></td>
        <td>
          <select class="model-purpose">
            ${options}
          </select>
        </td>
        <td>${badge(m.status)}</td>
        <td>${escapeHtml(String(m.gguf_files || 0))}</td>
        <td>${Number(m.size_gb || 0).toFixed(2)}</td>
      </tr>
    `;
  });

  el("modelTable").innerHTML = rows.join("");

  const enabledCount = (settings.models || []).filter((x) => x.enabled).length;
  el("modelSummary").textContent = `${enabledCount} enabled / ${(settings.models || []).length} total`;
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

async function activateAndOpen() {
  const payload = buildPayload();
  payload.active_profile = state.selectedProfile;

  const res = await fetch("/api/activate", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);

  const out = await res.json();
  if (!out.ok) throw new Error(out.error || "activate failed");

  window.location.href = out.mission_url || "/mission.html";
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
  el("enableAllBtn").addEventListener("click", () => {
    document.querySelectorAll(".model-enabled").forEach((box) => {
      const row = box.closest("tr");
      const statusCell = row.children[3]?.textContent || "";
      if (statusCell.toLowerCase().includes("downloaded")) {
        box.checked = true;
      }
    });
  });

  el("disableAllBtn").addEventListener("click", () => {
    document.querySelectorAll(".model-enabled").forEach((box) => {
      box.checked = false;
    });
  });

  el("saveBtn").addEventListener("click", async () => {
    el("saveStatus").textContent = "Saving...";
    try {
      await saveSettings();
      el("saveStatus").textContent = "Saved";
    } catch (err) {
      el("saveStatus").textContent = `Save failed: ${err.message}`;
    }
  });

  el("activateBtn").addEventListener("click", async () => {
    el("saveStatus").textContent = "Activating...";
    try {
      await saveSettings();
      await activateAndOpen();
    } catch (err) {
      el("saveStatus").textContent = `Activation failed: ${err.message}`;
    }
  });
}

async function init() {
  try {
    const settings = await fetchSettings();
    state.settings = settings;
    state.selectedProfile = settings.active_profile || "interaction";

    renderProfiles(settings);
    renderModels(settings);
    wireActions();
    wireTerminal();
  } catch (err) {
    el("saveStatus").textContent = `Load failed: ${err.message}`;
  }
}

init();
