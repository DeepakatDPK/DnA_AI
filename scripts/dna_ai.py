#!/usr/bin/env python3
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

PROFILES = ("nvidia-max", "dynamic-max", "balanced", "cpu-only")
CONNECTOR_TYPES = ("filesystem", "url-feed", "api", "webhook")
EXTS = {".md", ".txt", ".json", ".yml", ".yaml", ".ps1", ".csv"}
SHARD_RE = re.compile(r"^(?P<base>.+)-(?P<idx>\d{5})-of-(?P<total>\d{5})\.gguf$", re.IGNORECASE)
ROOT_DEFAULT = Path(__file__).resolve().parents[1]


def now_iso() -> str:
    return dt.datetime.now().replace(microsecond=0).isoformat()


def fail(msg: str, code: int = 1) -> int:
    print(f"Error: {msg}", file=sys.stderr)
    return code


def root_from_arg(v: str | None) -> Path:
    return Path(v).expanduser().resolve() if v else ROOT_DEFAULT


def prepend_path(env: dict[str, str], path: Path) -> None:
    if not path.is_dir():
        return
    p = str(path)
    cur = [x for x in env.get("Path", "").split(";") if x]
    if not any(x.lower() == p.lower() for x in cur):
        env["Path"] = ";".join([p] + cur)


def with_llama_env(root: Path, env_in: dict[str, str] | None = None) -> tuple[dict[str, str], Path, Path]:
    env = dict(env_in or os.environ)
    llama_bin = root / "llama.cpp" / "bin"
    models = root / "Models"
    if not llama_bin.is_dir():
        raise FileNotFoundError(f"llama.cpp bin directory not found: {llama_bin}")
    if not models.is_dir():
        raise FileNotFoundError(f"Models directory not found: {models}")
    prepend_path(env, llama_bin)
    env["LLAMA_MODELS_DIR"] = str(models)
    return env, llama_bin, models


def newest_dir(root: Path, glob_pat: str) -> Path | None:
    if not root.is_dir():
        return None
    cands = [p for p in root.glob(glob_pat) if p.is_dir()]
    if not cands:
        return None
    cands.sort(key=lambda p: p.stat().st_mtime, reverse=True)
    return cands[0]


def first_file(paths: list[Path]) -> Path | None:
    for p in paths:
        if p and p.is_file():
            return p
    return None


def with_agent_env(env_in: dict[str, str] | None = None) -> tuple[dict[str, str], dict[str, str]]:
    env = dict(env_in or os.environ)
    userprofile = Path(os.environ.get("USERPROFILE", str(Path.home())))
    appdata = Path(os.environ.get("APPDATA", ""))
    localappdata = Path(os.environ.get("LOCALAPPDATA", ""))

    user_local = userprofile / ".local" / "bin"
    py_scripts = appdata / "Python" / "Python311" / "Scripts" if str(appdata) else Path()
    winget_root = localappdata / "Microsoft" / "WinGet" / "Packages" if str(localappdata) else Path()
    wt_pkg = newest_dir(winget_root, "max-sixty.worktrunk*") if winget_root else None
    oc_pkg = newest_dir(winget_root, "SST.opencode*") if winget_root else None

    for d in (user_local, py_scripts, wt_pkg, oc_pkg):
        if d and d.is_dir():
            prepend_path(env, d)

    wt = first_file([wt_pkg / "git-wt.exe" if wt_pkg else Path(), wt_pkg / "wt.exe" if wt_pkg else Path()])
    if not wt and shutil.which("git-wt"):
        wt = Path(shutil.which("git-wt") or "")
    if not wt and shutil.which("wt"):
        wt = Path(shutil.which("wt") or "")
    aider = first_file([user_local / "aider.exe", py_scripts / "aider.exe"])
    if not aider and shutil.which("aider"):
        aider = Path(shutil.which("aider") or "")
    opencode = first_file([oc_pkg / "opencode.exe" if oc_pkg else Path()])
    if not opencode and shutil.which("opencode"):
        opencode = Path(shutil.which("opencode") or "")

    vals = {
        "DNA_WORKTRUNK_EXE": str(wt) if wt else "",
        "DNA_AIDER_EXE": str(aider) if aider else "",
        "DNA_OPENCODE_EXE": str(opencode) if opencode else "",
    }
    for k, v in vals.items():
        env[k] = v
    return env, vals


def ggufs(models: Path) -> list[Path]:
    return sorted([p for p in models.rglob("*.gguf") if p.is_file()], key=lambda p: str(p).lower())


def is_shard(p: Path) -> bool:
    return SHARD_RE.match(p.name) is not None


def resolve_model(model: str | None, models: Path) -> Path:
    if model:
        p = Path(model)
        if not p.exists():
            alt = models / model
            if alt.exists():
                p = alt
        p = p.resolve()
        if not p.exists():
            raise FileNotFoundError(f"Model path does not exist: {model}")
        if p.is_dir():
            files = sorted([f for f in p.glob("*.gguf") if f.is_file()], key=lambda f: f.name.lower())
            if not files:
                raise FileNotFoundError(f"No .gguf model files found in directory: {p}")
            non = [f for f in files if not is_shard(f)]
            return non[0] if non else files[0]
        return p
    files = ggufs(models)
    if not files:
        raise FileNotFoundError(f"No .gguf model files found under: {models}")
    non = [f for f in files if not is_shard(f)]
    return non[0] if non else files[0]


def rec_ctx(model_path: Path, profile: str, requested: int) -> int:
    if requested > 0:
        return requested
    size = model_path.stat().st_size / (1024**3)
    if profile == "nvidia-max":
        return 12288 if size <= 4 else 8192 if size <= 10 else 4096 if size <= 25 else 3072 if size <= 50 else 2048
    if profile == "dynamic-max":
        return 12288 if size <= 4 else 8192 if size <= 10 else 6144 if size <= 25 else 3072 if size <= 50 else 2048
    if profile == "balanced":
        return 8192 if size <= 10 else 4096 if size <= 25 else 2048
    if profile == "cpu-only":
        return 4096 if size <= 10 else 2048
    return 4096


def eff_ngl(requested: str | None, profile: str) -> str:
    if requested:
        return requested
    if profile == "cpu-only":
        return "0"
    if profile == "nvidia-max":
        return "all"
    return "auto"


def eff_dev(requested: str | None, profile: str) -> str:
    if requested:
        return requested
    if profile == "nvidia-max":
        return "Vulkan1"
    if profile == "cpu-only":
        return "none"
    return ""


def run(cmd: list[str], env: dict[str, str] | None = None, cwd: Path | None = None) -> int:
    return subprocess.run(cmd, env=env, cwd=str(cwd) if cwd else None, check=False).returncode


def table(headers: list[str], rows: list[list[str]]) -> str:
    w = [len(h) for h in headers]
    for r in rows:
        for i, c in enumerate(r):
            w[i] = max(w[i], len(c))
    def fmt(r: list[str]) -> str:
        return " | ".join(v.ljust(w[i]) for i, v in enumerate(r))
    out = [fmt(headers), "-+-".join("-" * x for x in w)]
    out.extend(fmt(r) for r in rows)
    return "\n".join(out)


def entries(models: Path) -> list[dict[str, Any]]:
    files = ggufs(models)
    grp: dict[Path, list[Path]] = {}
    for f in files:
        grp.setdefault(f.parent, []).append(f)
    out = []
    for folder in sorted(grp.keys(), key=lambda p: str(p).lower()):
        fs = sorted(grp[folder], key=lambda p: p.name.lower())
        size_gb = round(sum(f.stat().st_size for f in fs) / (1024**3), 2)
        non = [f for f in fs if not is_shard(f)]
        status, detail, launch = "Ready", "single-file", ""
        if non:
            launch = str(non[0])
        else:
            parsed = []
            for f in fs:
                m = SHARD_RE.match(f.name)
                if m:
                    parsed.append((int(m.group("idx")), int(m.group("total")), f))
            if not parsed:
                status, detail = "Unknown", "unrecognized naming"
            else:
                totals = sorted(set(x[1] for x in parsed))
                if len(totals) != 1:
                    status, detail = "Mixed", "mixed shard totals"
                else:
                    total = totals[0]
                    present = sorted(set(x[0] for x in parsed))
                    cnt = len(present)
                    if cnt == total and 1 in present:
                        status, detail = "Ready", f"sharded {cnt}/{total}"
                        one = [x[2] for x in parsed if x[0] == 1]
                        launch = str(one[0] if one else parsed[0][2])
                    else:
                        status, detail = "Downloading", f"sharded {cnt}/{total}"
        out.append(
            {"folder_name": folder.name, "status": status, "detail": detail, "file_count": len(fs), "size_gb": size_gb, "launch_path": launch}
        )
    return out


def reg_path(root: Path) -> Path:
    return root / "connectors" / "registry" / "connector-registry.json"


def items_path(root: Path) -> Path:
    return root / "runtime" / "ingestion" / "connector-items.jsonl"


def index_path(root: Path) -> Path:
    return root / "runtime" / "ingestion" / "knowledge-index.json"


def multi_runtime_path(root: Path) -> Path:
    return root / "runtime" / "config" / "llama-multi-runtime.json"


def slug(text: str) -> str:
    out = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return out or "model"


def pid_running(pid: int) -> bool:
    done = subprocess.run(
        ["tasklist", "/FI", f"PID eq {int(pid)}"],
        capture_output=True,
        text=True,
        check=False,
    )
    text = (done.stdout or "") + "\n" + (done.stderr or "")
    return ("No tasks are running" not in text) and (str(int(pid)) in text)


def find_alias_in_models_payload(payload: Any, alias: str) -> bool:
    if not isinstance(payload, dict):
        return False
    target = alias.lower()
    rows = payload.get("data") if isinstance(payload.get("data"), list) else payload.get("models")
    if not isinstance(rows, list):
        return False
    for row in rows:
        if not isinstance(row, dict):
            continue
        for key in ("id", "name", "model"):
            value = row.get(key)
            if isinstance(value, str) and value.lower() == target:
                return True
        aliases = row.get("aliases")
        if isinstance(aliases, list):
            for value in aliases:
                if isinstance(value, str) and value.lower() == target:
                    return True
    return False


def probe_server(host: str, port: int, alias: str = "", timeout_sec: float = 2.0) -> tuple[bool, bool, str]:
    url = f"http://{host}:{port}/v1/models"
    try:
        with urllib.request.urlopen(url, timeout=timeout_sec) as response:
            payload = json.loads(response.read().decode("utf-8", errors="ignore"))
        if alias:
            alias_ok = find_alias_in_models_payload(payload, alias)
            return True, alias_ok, ""
        return True, True, ""
    except Exception as exc:
        return False, False, str(exc)


def stop_pid(pid: int) -> bool:
    done = subprocess.run(["taskkill", "/PID", str(int(pid)), "/F"], capture_output=True, text=True, check=False)
    return done.returncode == 0


def stop_all_llama_servers() -> bool:
    done = subprocess.run(["taskkill", "/IM", "llama-server.exe", "/F"], capture_output=True, text=True, check=False)
    return done.returncode == 0


def read_control_settings_models(root: Path) -> list[str]:
    settings_file = root / "runtime" / "config" / "control-center-settings.json"
    settings = load_json(settings_file, {})
    rows = settings.get("models", [])
    if not isinstance(rows, list):
        return []
    out: list[str] = []
    for row in rows:
        if not isinstance(row, dict):
            continue
        if not bool(row.get("enabled", False)):
            continue
        folder = str(row.get("folder", "")).strip()
        if folder:
            out.append(folder)
    return out


def resolve_multi_models(root: Path, requested_models: list[str], from_settings: bool, max_models: int) -> list[Path]:
    _, _, models_dir = with_llama_env(root)
    model_inputs: list[str] = [str(x).strip() for x in requested_models if str(x).strip()]
    if from_settings:
        model_inputs.extend(read_control_settings_models(root))

    resolved: list[Path] = []
    seen: set[str] = set()

    for model_input in model_inputs:
        model_path = resolve_model(model_input, models_dir)
        key = str(model_path).lower()
        if key not in seen:
            seen.add(key)
            resolved.append(model_path)

    if not resolved:
        resolved.append(resolve_model("", models_dir))

    if max_models > 0:
        resolved = resolved[:max_models]
    return resolved


def load_json(p: Path, default: Any) -> Any:
    if not p.is_file():
        return default
    try:
        return json.loads(p.read_text(encoding="utf-8-sig"))
    except Exception:
        return default


def save_json(p: Path, obj: Any) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(obj, indent=2), encoding="utf-8")


def parse_jsonl(p: Path) -> list[dict[str, Any]]:
    if not p.is_file():
        return []
    out = []
    for ln in p.read_text(encoding="utf-8", errors="ignore").splitlines():
        ln = ln.strip()
        if not ln:
            continue
        try:
            obj = json.loads(ln)
            if isinstance(obj, dict):
                out.append(obj)
        except Exception:
            pass
    return out


def rebuild_index(items: Path, idx: Path) -> dict[str, Any]:
    recs = parse_jsonl(items)
    grp: dict[str, list[dict[str, Any]]] = {}
    for r in recs:
        grp.setdefault(str(r.get("connector_name", "")), []).append(r)
    rows = []
    for name, rs in grp.items():
        rs2 = sorted(rs, key=lambda x: str(x.get("ingested_at", "")), reverse=True)
        srcs = sorted(set(str(x.get("source", "")) for x in rs if str(x.get("source", ""))))
        rows.append({"connector_name": name, "item_count": len(rs), "last_ingested_at": str(rs2[0].get("ingested_at", "")) if rs2 else "", "sources": srcs})
    obj = {"generated_at": now_iso(), "total_items": len(recs), "connectors": sorted(rows, key=lambda x: str(x.get("connector_name", "")).lower())}
    save_json(idx, obj)
    return obj


def ps_script(root: Path, name: str) -> Path:
    n = Path(name).name
    if not n.lower().endswith(".ps1"):
        n += ".ps1"
    p = root / "scripts" / n
    if not p.is_file():
        raise FileNotFoundError(f"PowerShell script not found: {p}")
    return p


def run_ps(root: Path, name: str, args: list[str], llama_env: bool = False, agent_env: bool = False) -> int:
    env = dict(os.environ)
    if llama_env:
        env, _, _ = with_llama_env(root, env)
    if agent_env:
        env, _ = with_agent_env(env)
    p = ps_script(root, name)
    cmd = ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(p)] + args
    return run(cmd, env=env, cwd=root)


def cmd_env_llama(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    try:
        _, llama_bin, models = with_llama_env(root)
    except Exception as exc:
        return fail(str(exc))
    print("Session environment values resolved (Python process scope).")
    print(f"Llama bin:   {llama_bin}")
    print(f"Models dir:  {models}")
    if a.emit_powershell:
        print(f"$env:Path = \"{llama_bin};$env:Path\"")
        print(f"$env:LLAMA_MODELS_DIR = \"{models}\"")
    return 0


def cmd_env_agent(a: argparse.Namespace) -> int:
    _, vals = with_agent_env()
    print("Session agent tooling values resolved (Python process scope).")
    print(f"Worktrunk: {vals['DNA_WORKTRUNK_EXE']}")
    print(f"Aider:     {vals['DNA_AIDER_EXE']}")
    print(f"OpenCode:  {vals['DNA_OPENCODE_EXE']}")
    return 0


def cmd_models(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    models = root / "Models"
    if not models.is_dir():
        return fail(f"Models directory not found: {models}")
    if a.numbered:
        es = entries(models)
        if a.json:
            print(json.dumps({"total": len(es), "items": es}, indent=2))
            return 0
        rows = [[str(i + 1), e["folder_name"], e["status"], e["detail"], str(e["file_count"]), f"{e['size_gb']:.2f}"] for i, e in enumerate(es)]
        print(table(["#", "Folder", "Status", "Detail", "Files", "Size GB"], rows) if rows else "(No .gguf files found.)")
        return 0
    fs = ggufs(models)
    items = [{"path": str(f), "size_gb": round(f.stat().st_size / (1024**3), 2)} for f in fs]
    if a.json:
        print(json.dumps({"total": len(items), "items": items}, indent=2))
        return 0
    rows = [[x["path"], f"{x['size_gb']:.2f}"] for x in items]
    print(table(["Path", "Size GB"], rows) if rows else "(No .gguf files found.)")
    return 0


def cmd_open_shell(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    try:
        _, _, models = with_llama_env(root)
    except Exception as exc:
        return fail(str(exc))
    es = entries(models)
    print("Available models (numbered):")
    for i, e in enumerate(es, start=1):
        print(f"  [{i}] {e['folder_name']} | {e['status']} | {e['detail']} | {e['file_count']} files | {e['size_gb']:.2f} GB")
    if a.list_only:
        return 0
    raw = str(a.auto_select_number) if a.auto_select_number is not None else input("Model number (Enter to skip): ").strip()
    if not raw:
        return 0
    try:
        idx = int(raw)
    except ValueError:
        return fail("Invalid number.")
    if idx < 1 or idx > len(es):
        return fail("Out of range.")
    sel = es[idx - 1]
    if not sel["launch_path"]:
        return fail(f"Cannot launch '{sel['folder_name']}' yet: {sel['status']} ({sel['detail']}).")
    ns = argparse.Namespace(**vars(a))
    ns.model, ns.system_prompt, ns.prompt = sel["launch_path"], "You are a helpful assistant.", ""
    ns.context, ns.gpu_layers, ns.device = 0, "", ""
    ns.temperature, ns.threads, ns.single_turn, ns.predict, ns.performance_profile = 0.7, 0, False, 512, "dynamic-max"
    return cmd_chat(ns)


def cmd_chat(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    try:
        env, _, models = with_llama_env(root)
        exe = root / "llama.cpp" / "bin" / "llama-cli.exe"
        if not exe.is_file():
            return fail(f"llama-cli.exe not found: {exe}")
        m = resolve_model(a.model, models)
        ctx, ngl, dev = rec_ctx(m, a.performance_profile, a.context), eff_ngl(a.gpu_layers, a.performance_profile), eff_dev(a.device, a.performance_profile)
        th = a.threads if a.threads > 0 else (os.cpu_count() or 1)
        cmd = [str(exe), "-m", str(m), "-c", str(ctx), "-ngl", str(ngl), "--temp", str(a.temperature), "-t", str(th), "-tb", str(th), "-fit", "on", "-cnv", "--jinja", "-sys", a.system_prompt]
        if dev:
            cmd += ["-dev", dev]
        if a.prompt:
            cmd += ["-p", a.prompt]
        if a.single_turn:
            if not a.prompt:
                return fail("--single-turn requires --prompt")
            cmd += ["-st", "-n", str(a.predict)]
        return run(cmd, env=env, cwd=root)
    except Exception as exc:
        return fail(str(exc))


def cmd_server(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    try:
        env, _, models = with_llama_env(root)
        exe = root / "llama.cpp" / "bin" / "llama-server.exe"
        if not exe.is_file():
            return fail(f"llama-server.exe not found: {exe}")
        m = resolve_model(a.model, models)
        ctx, ngl, dev = rec_ctx(m, a.performance_profile, a.context), eff_ngl(a.gpu_layers, a.performance_profile), eff_dev(a.device, a.performance_profile)
        th = a.threads if a.threads > 0 else (os.cpu_count() or 1)
        cmd = [str(exe), "-m", str(m), "--host", a.listen_host, "--port", str(a.port), "-c", str(ctx), "-ngl", str(ngl), "-t", str(th), "-tb", str(th), "-fit", "on", "-a", a.alias, "--jinja"]
        if dev:
            cmd += ["-dev", dev]
        if a.api_key:
            cmd += ["--api-key", a.api_key]
        return run(cmd, env=env, cwd=root)
    except Exception as exc:
        return fail(str(exc))


def cmd_multi_server_start(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    try:
        env, _, _ = with_llama_env(root)
        exe = root / "llama.cpp" / "bin" / "llama-server.exe"
        if not exe.is_file():
            return fail(f"llama-server.exe not found: {exe}")

        if a.replace_existing:
            cmd_multi_server_stop(argparse.Namespace(project_root=str(root), all_llama=False, json=False))

        model_paths = resolve_multi_models(
            root=root,
            requested_models=list(a.model or []),
            from_settings=bool(a.from_settings),
            max_models=int(a.max_models),
        )

        base_port = int(a.base_port)
        if base_port < 1 or base_port > 65535:
            return fail("--base-port must be in range 1..65535")

        threads = a.threads if a.threads > 0 else (os.cpu_count() or 1)
        ngl = eff_ngl(a.gpu_layers, a.performance_profile)
        dev = eff_dev(a.device, a.performance_profile)

        log_dir = root / "runtime" / "logs" / "llama-multi"
        log_dir.mkdir(parents=True, exist_ok=True)
        runtime_file = multi_runtime_path(root)
        runtime_file.parent.mkdir(parents=True, exist_ok=True)

        instances: list[dict[str, Any]] = []
        alias_seen: set[str] = set()

        for idx, model_path in enumerate(model_paths):
            port = base_port + idx
            if port > 65535:
                return fail(f"Port out of range while assigning model index {idx}: {port}")

            base_alias = f"{a.alias_prefix}-{slug(model_path.parent.name)}"
            alias = base_alias
            serial = 2
            while alias.lower() in alias_seen:
                alias = f"{base_alias}-{serial}"
                serial += 1
            alias_seen.add(alias.lower())

            ctx = rec_ctx(model_path, a.performance_profile, a.context)
            stdout_log = log_dir / f"{alias}-{port}.out.log"
            stderr_log = log_dir / f"{alias}-{port}.err.log"

            cmd = [
                str(exe),
                "-m",
                str(model_path),
                "--host",
                a.listen_host,
                "--port",
                str(port),
                "-c",
                str(ctx),
                "-ngl",
                str(ngl),
                "-t",
                str(threads),
                "-tb",
                str(threads),
                "-fit",
                "on",
                "-a",
                alias,
                "--jinja",
            ]
            if dev:
                cmd += ["-dev", dev]
            if a.api_key:
                cmd += ["--api-key", a.api_key]

            creationflags = 0
            if os.name == "nt":
                creationflags = getattr(subprocess, "DETACHED_PROCESS", 0) | getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)

            with stdout_log.open("ab") as out_h, stderr_log.open("ab") as err_h:
                proc = subprocess.Popen(
                    cmd,
                    cwd=str(root),
                    env=env,
                    stdout=out_h,
                    stderr=err_h,
                    creationflags=creationflags,
                )

            ready = False
            alias_ready = False
            probe_error = ""
            wait_sec = max(0, int(a.wait_ready_sec))
            if wait_sec > 0:
                deadline = time.time() + wait_sec
                while time.time() < deadline:
                    if proc.poll() is not None:
                        probe_error = f"process exited with code {proc.returncode}"
                        break
                    ok, alias_ok, probe_error = probe_server(a.listen_host, port, alias=alias, timeout_sec=2.0)
                    if ok:
                        ready = True
                        alias_ready = alias_ok
                        if alias_ok:
                            break
                    time.sleep(0.7)

            instances.append(
                {
                    "pid": int(proc.pid),
                    "model_path": str(model_path),
                    "folder": model_path.parent.name,
                    "alias": alias,
                    "host": a.listen_host,
                    "port": int(port),
                    "performance_profile": a.performance_profile,
                    "context": int(ctx),
                    "threads": int(threads),
                    "ready": bool(ready),
                    "alias_ready": bool(alias_ready),
                    "error": probe_error,
                    "stdout_log": str(stdout_log),
                    "stderr_log": str(stderr_log),
                    "started_at": now_iso(),
                }
            )

        runtime = {
            "generated_at": now_iso(),
            "project_root": str(root),
            "listen_host": a.listen_host,
            "base_port": int(base_port),
            "performance_profile": a.performance_profile,
            "instances": instances,
        }
        save_json(runtime_file, runtime)

        rows = []
        for item in instances:
            rows.append(
                [
                    str(item["pid"]),
                    item["alias"],
                    str(item["port"]),
                    "yes" if item["ready"] else "no",
                    "yes" if item["alias_ready"] else "no",
                    item["folder"],
                ]
            )
        print(table(["PID", "Alias", "Port", "Ready", "Alias OK", "Folder"], rows))
        print(f"Runtime file: {runtime_file}")
        return 0
    except Exception as exc:
        return fail(str(exc))


def cmd_multi_server_status(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    runtime = load_json(multi_runtime_path(root), {})
    items = runtime.get("instances", [])
    if not isinstance(items, list) or not items:
        if a.json:
            print(json.dumps({"total": 0, "instances": []}, indent=2))
        else:
            print("(no multi-server runtime found)")
        return 0

    host = str(runtime.get("listen_host", "127.0.0.1"))
    out = []
    for item in items:
        if not isinstance(item, dict):
            continue
        pid = int(item.get("pid", 0))
        port = int(item.get("port", 0))
        alias = str(item.get("alias", ""))
        running = pid_running(pid) if pid > 0 else False
        online, alias_ok, probe_error = probe_server(host, port, alias=alias, timeout_sec=2.0)
        row = dict(item)
        row["running"] = bool(running)
        row["online"] = bool(online)
        row["alias_ok"] = bool(alias_ok)
        row["probe_error"] = probe_error
        out.append(row)

    if a.json:
        print(json.dumps({"total": len(out), "instances": out}, indent=2))
        return 0

    rows = []
    for item in out:
        rows.append(
            [
                str(item.get("pid", "")),
                str(item.get("alias", "")),
                str(item.get("port", "")),
                "yes" if item.get("running") else "no",
                "yes" if item.get("online") else "no",
                "yes" if item.get("alias_ok") else "no",
                str(item.get("folder", "")),
            ]
        )
    print(table(["PID", "Alias", "Port", "Running", "Online", "Alias OK", "Folder"], rows))
    return 0


def cmd_multi_server_stop(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    stopped: list[int] = []

    runtime_file = multi_runtime_path(root)
    runtime = load_json(runtime_file, {})
    items = runtime.get("instances", []) if isinstance(runtime, dict) else []
    if isinstance(items, list):
        for item in items:
            if not isinstance(item, dict):
                continue
            pid = int(item.get("pid", 0))
            if pid <= 0:
                continue
            if stop_pid(pid):
                stopped.append(pid)

    if bool(a.all_llama):
        stop_all_llama_servers()

    save_json(
        runtime_file,
        {
            "generated_at": now_iso(),
            "project_root": str(root),
            "listen_host": "",
            "base_port": 0,
            "performance_profile": "",
            "instances": [],
        },
    )

    if a.json:
        print(json.dumps({"stopped_count": len(stopped), "stopped_pids": stopped}, indent=2))
        return 0

    print(f"Stopped instances: {len(stopped)}")
    if stopped:
        print("PIDs:", ", ".join(str(pid) for pid in stopped))
    if a.all_llama:
        print("Issued stop-all for llama-server.exe processes.")
    return 0


def cmd_connector_register(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    reg = load_json(reg_path(root), {"connectors": []})
    rows = list(reg.get("connectors", []))
    ex = next((r for r in rows if str(r.get("name", "")) == a.name), None)
    if ex:
        ex.update({"type": a.type, "source": a.source, "enabled": bool(a.enabled), "tags": list(a.tags or []), "notes": a.notes or "", "updated_at": now_iso()})
        action = "updated"
    else:
        rows.append({"name": a.name, "type": a.type, "source": a.source, "enabled": bool(a.enabled), "tags": list(a.tags or []), "notes": a.notes or "", "created_at": now_iso()})
        action = "created"
    save_json(reg_path(root), {"connectors": sorted(rows, key=lambda r: str(r.get("name", "")).lower())})
    print(f"Connector {action}: {a.name}")
    return 0


def cmd_connector_list(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    rows = list(load_json(reg_path(root), {"connectors": []}).get("connectors", []))
    if a.only_enabled:
        rows = [r for r in rows if bool(r.get("enabled", False))]
    rows = sorted(rows, key=lambda r: str(r.get("name", "")).lower())
    if a.json:
        print(json.dumps({"total": len(rows), "items": rows}, indent=2))
        return 0
    if not rows:
        print("(no connectors found)")
        return 0
    trows = [[str(r.get("name", "")), str(r.get("type", "")), str(bool(r.get("enabled", False))), str(r.get("source", "")), ",".join([str(x) for x in r.get("tags", [])])] for r in rows]
    print(table(["Name", "Type", "Enabled", "Source", "Tags"], trows))
    return 0


def cmd_connector_ingest(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    items, idx = items_path(root), index_path(root)
    items.parent.mkdir(parents=True, exist_ok=True)
    if not items.exists():
        items.touch()
    if a.rebuild_index_only:
        obj = rebuild_index(items, idx)
        print(f"Knowledge index rebuilt. Total items: {obj.get('total_items', 0)}")
        return 0
    conn = None
    if a.connector_name:
        for r in load_json(reg_path(root), {"connectors": []}).get("connectors", []):
            if str(r.get("name", "")) == a.connector_name:
                conn = r
                break
        if conn is None:
            return fail(f"Connector '{a.connector_name}' not found.")
        if not a.force and not bool(conn.get("enabled", False)):
            return fail(f"Connector '{a.connector_name}' is disabled. Use --force.")
    name, ctype, source, tags = "manual", "filesystem", "", ["manual"]
    if conn:
        name, ctype, source = str(conn.get("name", "")), str(conn.get("type", "filesystem")), str(conn.get("source", ""))
        tags = [str(x) for x in conn.get("tags", [])] if isinstance(conn.get("tags", []), list) else ["manual"]
    if a.input_path:
        ctype, source, name = "filesystem", a.input_path, ("manual-filesystem" if not conn else name)
    if a.url:
        ctype, source, name = "url-feed", a.url, ("manual-url" if not conn else name)
    if not source:
        return fail("No source resolved. Use --connector-name, --input-path, or --url.")
    recs = []
    if ctype == "filesystem":
        p = Path(source).expanduser()
        if not p.exists():
            return fail(f"Input path not found: {source}")
        fs = sorted([x for x in p.rglob("*") if x.is_file() and x.suffix.lower() in EXTS], key=lambda x: str(x).lower())[: a.max_files] if p.is_dir() else [p]
        for f in fs:
            txt = f.read_text(encoding="utf-8", errors="ignore").strip()
            if not txt:
                continue
            txt = txt[: a.max_chars_per_item]
            recs.append({"ingested_at": now_iso(), "connector_name": name, "source": str(f.resolve()), "content": txt, "content_chars": len(txt), "tags": list(tags), "hash": hashlib.sha256(txt.encode("utf-8")).hexdigest()})
    elif ctype in ("url-feed", "api", "webhook"):
        try:
            with urllib.request.urlopen(source, timeout=30) as r:
                txt = r.read().decode("utf-8", errors="ignore").strip()
        except urllib.error.URLError as exc:
            return fail(f"Failed to fetch URL source: {source}. {exc}")
        if not txt:
            return fail(f"No content returned from URL source: {source}")
        txt = txt[: a.max_chars_per_item]
        recs.append({"ingested_at": now_iso(), "connector_name": name, "source": source, "content": txt, "content_chars": len(txt), "tags": list(tags), "hash": hashlib.sha256(txt.encode("utf-8")).hexdigest()})
    else:
        return fail(f"Unsupported connector type: {ctype}")
    if not recs:
        return fail("No records generated for ingestion.")
    with items.open("a", encoding="utf-8") as h:
        for r in recs:
            h.write(json.dumps(r, ensure_ascii=False) + "\n")
    obj = rebuild_index(items, idx)
    print(f"Ingestion complete: {len(recs)} record(s).")
    print(f"Connector: {name}")
    print(f"Knowledge index total items: {obj.get('total_items', 0)}")
    return 0


def cmd_connector_query(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    recs = parse_jsonl(items_path(root))
    terms = sorted(set([t for t in a.query.lower().split() if t])) or [a.query.lower()]
    out = []
    for r in recs:
        hay = (str(r.get("content", "")) + "\n" + str(r.get("source", ""))).lower()
        score = sum(len(re.findall(re.escape(t), hay)) for t in terms if t)
        if score <= 0:
            continue
        sn = re.sub(r"\s+", " ", str(r.get("content", "")).strip())[: a.max_snippet_chars]
        out.append({"connector_name": str(r.get("connector_name", "")), "score": score, "source": str(r.get("source", "")), "ingested_at": str(r.get("ingested_at", "")), "snippet": sn})
    out.sort(key=lambda x: (-int(x["score"]), str(x["ingested_at"])))
    top = out[: a.top_k]
    if a.json:
        print(json.dumps({"query": a.query, "total": len(top), "items": top}, indent=2))
        return 0
    if not top:
        print("(no matches)")
        return 0
    rows = [[x["connector_name"], str(x["score"]), x["source"], x["snippet"]] for x in top]
    print(table(["Connector", "Score", "Source", "Snippet"], rows))
    return 0


def cmd_list_scripts(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    scripts = sorted([p.name for p in (root / "scripts").glob("*.ps1")], key=lambda x: x.lower())
    if a.json:
        print(json.dumps({"total": len(scripts), "scripts": scripts}, indent=2))
    else:
        for s in scripts:
            print(s)
    return 0


def cmd_script(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    extra = a.script_args[1:] if a.script_args and a.script_args[0] == "--" else list(a.script_args or [])
    try:
        return run_ps(root, a.name, extra, llama_env=a.with_llama_env, agent_env=a.with_agent_env)
    except Exception as exc:
        return fail(str(exc))


def cmd_launch_dashboard(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    args = ["-ProjectRoot", str(root), "-Port", str(a.port), "-BindAddress", a.bind_address]
    if a.open_default_browser:
        args.append("-OpenInDefaultBrowser")
    if a.open_all_tabs:
        args.append("-OpenAllTabs")
    return run_ps(root, "launch-control-center.ps1", args, llama_env=True, agent_env=True)


def cmd_activate_dashboard(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    args = ["-ProjectRoot", str(root), "-Port", str(a.port), "-BindAddress", a.bind_address, "-LaunchMode", a.launch_mode]
    return run_ps(root, "activate-project-and-launch-dashboard.ps1", args, llama_env=True, agent_env=True)


def cmd_run_benchmark(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    return run_ps(root, "run-local-benchmark-oneclick.ps1", ["-ProjectRoot", str(root)], llama_env=True, agent_env=True)


def cmd_quality_audit(a: argparse.Namespace) -> int:
    root = root_from_arg(a.project_root)
    args = []
    if a.include_dashboard_smoke:
        args.append("-IncludeDashboardSmoke")
    if a.fail_on_issues:
        args.append("-FailOnIssues")
    if a.as_json:
        args.append("-AsJson")
    if a.output_file:
        args += ["-OutputFile", a.output_file]
    return run_ps(root, "run-quality-audit.ps1", args)


def parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="dna_ai.py", description="DnA AI Python control plane (native + bridge).")
    p.add_argument("--project-root", default=str(ROOT_DEFAULT))
    s = p.add_subparsers(dest="cmd", required=True)

    x = s.add_parser("env-llama", help="Resolve llama env values.")
    x.add_argument("--emit-powershell", action="store_true")
    x.set_defaults(func=cmd_env_llama)

    x = s.add_parser("env-agent", help="Resolve agent env values.")
    x.set_defaults(func=cmd_env_agent)

    x = s.add_parser("models", help="List models.")
    x.add_argument("--numbered", action="store_true")
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_models)

    x = s.add_parser("open-shell", help="Interactive numbered model launcher.")
    x.add_argument("--auto-select-number", type=int, default=None)
    x.add_argument("--list-only", action="store_true")
    x.set_defaults(func=cmd_open_shell)

    x = s.add_parser("chat", help="Run llama-cli chat.")
    x.add_argument("--model", default="")
    x.add_argument("--system-prompt", default="You are a helpful assistant.")
    x.add_argument("--prompt", default="")
    x.add_argument("--context", type=int, default=0)
    x.add_argument("--gpu-layers", default="")
    x.add_argument("--device", default="")
    x.add_argument("--temperature", type=float, default=0.7)
    x.add_argument("--threads", type=int, default=0)
    x.add_argument("--single-turn", action="store_true")
    x.add_argument("--predict", type=int, default=512)
    x.add_argument("--performance-profile", choices=PROFILES, default="dynamic-max")
    x.set_defaults(func=cmd_chat)

    x = s.add_parser("server", help="Run llama-server.")
    x.add_argument("--model", default="")
    x.add_argument("--listen-host", default="127.0.0.1")
    x.add_argument("--port", type=int, default=8080)
    x.add_argument("--context", type=int, default=0)
    x.add_argument("--gpu-layers", default="")
    x.add_argument("--device", default="")
    x.add_argument("--threads", type=int, default=0)
    x.add_argument("--alias", default="local-llm")
    x.add_argument("--api-key", default="")
    x.add_argument("--performance-profile", choices=PROFILES, default="dynamic-max")
    x.set_defaults(func=cmd_server)

    m = s.add_parser("multi-server", help="Run multiple llama-server instances together.")
    ms = m.add_subparsers(dest="multi_cmd", required=True)

    x = ms.add_parser("start", help="Start multiple models as parallel llama-server instances.")
    x.add_argument("--model", action="append", default=[], help="Model path/folder. Repeat for multiple models.")
    x.add_argument("--from-settings", action="store_true", help="Include enabled models from runtime control settings.")
    x.add_argument("--max-models", type=int, default=3, help="Maximum models to launch.")
    x.add_argument("--listen-host", default="127.0.0.1")
    x.add_argument("--base-port", type=int, default=8091)
    x.add_argument("--alias-prefix", default="local-llm")
    x.add_argument("--context", type=int, default=0)
    x.add_argument("--gpu-layers", default="")
    x.add_argument("--device", default="")
    x.add_argument("--threads", type=int, default=0)
    x.add_argument("--api-key", default="")
    x.add_argument("--performance-profile", choices=PROFILES, default="dynamic-max")
    x.add_argument("--replace-existing", action="store_true", help="Stop tracked multi-server instances before start.")
    x.add_argument("--wait-ready-sec", type=int, default=45, help="Readiness wait per model in seconds.")
    x.set_defaults(func=cmd_multi_server_start)

    x = ms.add_parser("status", help="Show status of tracked multi-server instances.")
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_multi_server_status)

    x = ms.add_parser("stop", help="Stop tracked multi-server instances.")
    x.add_argument("--all-llama", action="store_true", help="Also stop all llama-server.exe processes.")
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_multi_server_stop)

    c = s.add_parser("connector", help="Connector registry and ingestion.")
    cs = c.add_subparsers(dest="connector_cmd", required=True)
    x = cs.add_parser("register", help="Register/update connector.")
    x.add_argument("--name", required=True)
    x.add_argument("--type", choices=CONNECTOR_TYPES, required=True)
    x.add_argument("--source", required=True)
    x.add_argument("--enabled", type=lambda v: str(v).lower() in ("1", "true", "yes"), default=True)
    x.add_argument("--tags", nargs="*", default=[])
    x.add_argument("--notes", default="")
    x.set_defaults(func=cmd_connector_register)
    x = cs.add_parser("list", help="List connectors.")
    x.add_argument("--only-enabled", action="store_true")
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_connector_list)
    x = cs.add_parser("ingest", help="Ingest connector content.")
    x.add_argument("--connector-name", default="")
    x.add_argument("--input-path", default="")
    x.add_argument("--url", default="")
    x.add_argument("--max-files", type=int, default=20)
    x.add_argument("--max-chars-per-item", type=int, default=2400)
    x.add_argument("--force", action="store_true")
    x.add_argument("--rebuild-index-only", action="store_true")
    x.set_defaults(func=cmd_connector_ingest)
    x = cs.add_parser("query", help="Query ingestion context.")
    x.add_argument("--query", required=True)
    x.add_argument("--top-k", type=int, default=5)
    x.add_argument("--max-snippet-chars", type=int, default=260)
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_connector_query)

    x = s.add_parser("list-scripts", help="List bridgeable PowerShell scripts.")
    x.add_argument("--json", action="store_true")
    x.set_defaults(func=cmd_list_scripts)

    x = s.add_parser("script", help="Run PowerShell script via Python bridge.")
    x.add_argument("name")
    x.add_argument("script_args", nargs=argparse.REMAINDER)
    x.add_argument("--with-llama-env", action="store_true")
    x.add_argument("--with-agent-env", action="store_true")
    x.set_defaults(func=cmd_script)

    x = s.add_parser("launch-dashboard", help="Launch dashboard.")
    x.add_argument("--port", type=int, default=8090)
    x.add_argument("--bind-address", default="127.0.0.1")
    x.add_argument("--open-default-browser", action="store_true")
    x.add_argument("--open-all-tabs", action="store_true")
    x.set_defaults(func=cmd_launch_dashboard)

    x = s.add_parser("activate-dashboard", help="Activate environment and launch dashboard.")
    x.add_argument("--port", type=int, default=8090)
    x.add_argument("--bind-address", default="127.0.0.1")
    x.add_argument("--launch-mode", choices=("settings-only", "all-tabs", "default-browser"), default="all-tabs")
    x.set_defaults(func=cmd_activate_dashboard)

    x = s.add_parser("run-benchmark", help="Run one-click benchmark flow.")
    x.set_defaults(func=cmd_run_benchmark)

    x = s.add_parser("quality-audit", help="Run quality audit.")
    x.add_argument("--include-dashboard-smoke", action="store_true")
    x.add_argument("--fail-on-issues", action="store_true")
    x.add_argument("--as-json", action="store_true")
    x.add_argument("--output-file", default="")
    x.set_defaults(func=cmd_quality_audit)
    return p


def main(argv: list[str] | None = None) -> int:
    raw = list(argv if argv is not None else sys.argv[1:])
    if "--project-root" in raw:
        idx = raw.index("--project-root")
        if idx + 1 < len(raw):
            value = raw[idx + 1]
            del raw[idx : idx + 2]
            raw = ["--project-root", value] + raw
    else:
        for token in list(raw):
            if token.startswith("--project-root="):
                raw.remove(token)
                raw = [token] + raw
                break

    a = parser().parse_args(raw)
    try:
        return int(a.func(a))
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    raise SystemExit(main())
