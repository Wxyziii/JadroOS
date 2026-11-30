#!/usr/bin/env python3
"""Measure browser processes for a local workload in an isolated dev session."""
import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

HERE = Path(__file__).resolve().parent
HZ = os.sysconf("SC_CLK_TCK")


def snapshot(root):
    table = {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdecimal():
            continue
        try:
            fields = (entry / "stat").read_text().rsplit(")", 1)[1].split()
            table[int(entry.name)] = (int(fields[1]), int(fields[11]) + int(fields[12]))
        except (OSError, ValueError, IndexError):
            continue
    members = {root}
    while True:
        found = {pid for pid, (parent, _) in table.items() if parent in members}
        if found <= members:
            break
        members |= found
    result = {"ticks": {}, "rss_kib": 0, "pss_kib": 0, "pss_processes": 0,
              "processes": 0, "renderers": []}
    for pid in sorted(members & table.keys()):
        entry = Path("/proc") / str(pid)
        result["processes"] += 1
        result["ticks"][pid] = table[pid][1]
        try:
            status = dict(line.split(":", 1) for line in (entry / "status").read_text().splitlines())
            result["rss_kib"] += int(status["VmRSS"].split()[0]) if "VmRSS" in status else 0
            if b"--type=renderer" in (entry / "cmdline").read_bytes():
                result["renderers"].append({
                    key: status.get(key, "").strip() for key in ("Seccomp", "NoNewPrivs")
                })
        except OSError:
            continue
        try:
            pss = next(line for line in (entry / "smaps_rollup").read_text().splitlines()
                       if line.startswith("Pss:"))
            result["pss_kib"] += int(pss.split()[1])
            result["pss_processes"] += 1
        except (OSError, StopIteration):
            pass
    return result


def cpu(before, after, seconds):
    ticks = sum(end - before["ticks"].get(pid, 0) for pid, end in after["ticks"].items())
    return round(100 * ticks / HZ / seconds, 2)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def reply(self, data=b"", content_type="text/plain"):
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def route(self):
        url = urlsplit(self.path)
        key = parse_qs(url.query).get("run", [""])[0]
        return url.path, self.server.runs.get(key)

    def do_GET(self):
        path, run = self.route()
        if path == "/bench":
            self.reply(self.server.page, "text/html")
        elif path == "/manifest.webmanifest":
            self.reply((HERE / "manifest.webmanifest").read_bytes(), "application/manifest+json")
        elif path == "/icon.svg":
            self.reply((HERE / "icon.svg").read_bytes(), "image/svg+xml")
        elif path == "/clip.webm":
            self.reply(self.server.clip, "video/webm")
        elif path == "/start" and run:
            run["start"].wait(25)
            self.reply()
        else:
            self.send_error(404)

    def do_POST(self):
        path, run = self.route()
        if path not in ("/ready", "/done") or not run:
            self.send_error(404)
            return
        run[path[1:]] = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        run[path[1:] + "_time"] = time.monotonic()
        self.reply()


def launch(engine, chrome, profile, url):
    environment = os.environ.copy()
    if engine == "qt":
        environment.update(QT_QPA_PLATFORM="wayland",
                           XDG_DATA_HOME=str(profile / "data"),
                           XDG_CONFIG_HOME=str(profile / "config"),
                           XDG_CACHE_HOME=str(profile / "cache"))
        return ["/usr/lib/qt6/bin/qml", str(HERE / "WebWindow.qml"), "--", url], environment
    args = [str(chrome), "--ozone-platform=wayland", "--no-first-run",
            "--no-default-browser-check", "--disable-background-networking",
            "--window-size=850,580", f"--user-data-dir={profile}"]
    return args + ([f"--app={url}"] if engine == "app" else [url]), environment


def wait_for(runs, event, seconds):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if all(event in run for run in runs):
            return
        time.sleep(.025)
    raise RuntimeError(f"Timed out waiting for {event}")


def trial(server, engine, chrome, root, label, count, profile_label):
    processes, runs, handles = [], [], []
    try:
        for index in range(count):
            key = f"{engine}-{label}-{index}"
            run = {"start": threading.Event()}
            server.runs[key] = run
            runs.append(run)
            profile = root / "profiles" / f"{engine}-{profile_label}-{index}"
            profile.mkdir(parents=True, exist_ok=True)
            url = f"http://127.0.0.1:{server.server_port}/bench?run={key}"
            args, environment = launch(engine, chrome, profile, url)
            handle = (root / (key + ".log")).open("wb")
            handles.append(handle)
            run["launch"] = time.monotonic()
            processes.append(subprocess.Popen(args, env=environment, stdout=handle,
                                              stderr=handle, start_new_session=True))
        wait_for(runs, "ready", 20)
        pids = [p.pid for p in processes]
        idle_start = [snapshot(pid) for pid in pids]
        now = time.monotonic()
        time.sleep(2)
        idle = [snapshot(pid) for pid in pids]
        idle_seconds = time.monotonic() - now
        for run in runs:
            run["start"].set()
        now = time.monotonic()
        time.sleep(3)
        active = [snapshot(pid) for pid in pids]
        active_seconds = time.monotonic() - now
        # A compositor may throttle background windows. Only require the front
        # window's animation data in the three-window memory workload.
        wait_for(runs[-1:], "done", 12)
        results = []
        for run, prev, a, b in zip(runs, idle_start, idle, active, strict=True):
            idle_cpu = cpu(prev, a, idle_seconds)
            active_cpu = cpu(a, b, active_seconds)
            del a["ticks"]
            del b["ticks"]
            results.append({"startup_ms": round(1000 * (run["ready_time"] - run["launch"]), 1),
                            "viewport": run["ready"], "idle": a, "active": b,
                            "cpu_idle_pct": idle_cpu, "cpu_active_pct": active_cpu,
                            "page": run.get("done")})
        return {"engine": engine, "label": label, "windows": results}
    finally:
        for process in processes:
            try:
                os.killpg(process.pid, signal.SIGTERM)
                process.wait(timeout=3)
            except ProcessLookupError:
                pass
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
        for handle in handles:
            handle.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--chrome", type=Path, required=True)
    parser.add_argument("--clip", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--repeats", type=int, default=3)
    parser.add_argument("--engine", choices=("browser", "app", "qt"), action="append")
    parser.add_argument("--serve-only", action="store_true")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    runtime = os.getenv("XDG_RUNTIME_DIR", "/run/user")
    if not os.getenv("WAYLAND_DISPLAY", "").startswith(runtime + "/jadro."):
        parser.error("Use a private JadroOS nested Wayland socket.")
    if args.repeats < 1:
        parser.error("--repeats must be positive.")
    if not args.serve_only and (args.output / "profiles").exists():
        parser.error("Choose a new output directory so fresh profiles are actually new.")
    args.output.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", args.port if args.serve_only else 0), Handler)
    server.page = (HERE / "bench.html").read_bytes()
    server.clip = args.clip.read_bytes()
    server.runs = {}
    if args.serve_only:
        print(f"Fixture: http://127.0.0.1:{server.server_port}/bench", flush=True)
        server.serve_forever()
        return
    threading.Thread(target=server.serve_forever, daemon=True).start()
    engines = args.engine or ("browser", "app", "qt")
    for i in range(args.repeats):
        for engine in engines:
            for temperature in ("fresh", "reused"):
                result = trial(server, engine, args.chrome.resolve(), args.output,
                               f"{i}-{temperature}", 1, str(i))
                print(json.dumps(result), flush=True)
    for engine in engines:
        for i in range(args.repeats):
            result = trial(server, engine, args.chrome.resolve(), args.output,
                           f"multi-{i}", 3, f"multi-{i}")
            print(json.dumps(result), flush=True)


if __name__ == "__main__":
    main()
