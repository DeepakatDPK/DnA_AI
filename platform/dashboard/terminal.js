const el = (id) => document.getElementById(id);

function appendOut(text) {
  const node = el("cmdOutput");
  node.textContent += `\n${text}`;
  node.scrollTop = node.scrollHeight;
}

async function runCommand(command) {
  if (!command || !command.trim()) return;

  const timeoutSec = Number(el("timeoutInput").value || 25);
  appendOut(`\n> ${command}`);
  el("terminalStatus").textContent = "Running...";

  try {
    const res = await fetch("/api/terminal", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ command, timeout_sec: timeoutSec }),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);

    const out = await res.json();
    const result = out.result || {};

    if (result.stdout) appendOut(result.stdout.trimEnd());
    if (result.stderr) appendOut(`[stderr]\n${result.stderr.trimEnd()}`);

    appendOut(`[exit=${result.exit_code}] [${result.duration_ms}ms]`);
    el("terminalStatus").textContent = result.timed_out ? "Timed out" : "Ready";
  } catch (err) {
    appendOut(`[error] ${err.message}`);
    el("terminalStatus").textContent = "Error";
  }
}

function wire() {
  el("runBtn").addEventListener("click", () => runCommand(el("cmdInput").value));
  el("clearBtn").addEventListener("click", () => {
    el("cmdOutput").textContent = "DnA AI terminal ready.";
  });

  el("cmdInput").addEventListener("keydown", (e) => {
    if (e.key === "Enter") {
      runCommand(el("cmdInput").value);
    }
  });

  document.querySelectorAll(".chip[data-cmd]").forEach((chip) => {
    chip.addEventListener("click", () => {
      const cmd = chip.getAttribute("data-cmd") || "";
      el("cmdInput").value = cmd;
      runCommand(cmd);
    });
  });
}

wire();
