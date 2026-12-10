#!/usr/bin/env python3
"""Measure the CPU, GPU and power cost of cool-retro-term.

Each run launches an isolated instance (CRT_STANDALONE) of the given binary on a
throw-away copy of your settings, runs a scripted workload inside the terminal,
and samples for a fixed time:

  * GPU time of the process          /proc/<pid>/fdinfo  (drm-engine-* counters)
  * GPU time of the compositor       same, for gnome-shell (best effort)
  * CPU time of the process          /proc/<pid>/stat
  * frames presented                 CRTBENCH lines printed by the app (CRT_BENCH)
  * memory                           VmRSS and drm-resident-* counters
  * power of the whole computer      RAPL energy counters (package and GPU), where
                                     readable; includes everything else running
  * GPU clock                        gt_act_freq_mhz (Intel): GPU time is measured in
                                     busy time, which gets longer when the GPU clocks
                                     down under a light load

A configuration says what to measure:

    app             the application as it is
    app@240         the same, with the effects forced to 240 fps (CRT_BENCH_FPS)
    off             nothing is launched: power of the computer without the app

Configurations are separated by spaces. Example:
    scripts/bench.py --fullscreen --configs "off app app@30"

Leave the computer alone while it runs: the test window must stay visible and
focused. A window that is covered or on another workspace is not drawn at all,
and an unfocused one does not blink its cursor; such rows are marked invalid.
"""

import argparse
import csv
import glob
import json
import os
import re
import shutil
import signal
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLK_TCK = os.sysconf("SC_CLK_TCK")

# name -> shell command run inside the terminal, plus overrides of the profile,
# of the settings and of the environment for that workload.
WORKLOADS = {
    # Nothing happens; cursor does not blink.
    "idle": {"cmd": "sleep 100000", "profile": {"blinkingCursor": False}},
    # Nothing happens; cursor blinks.
    "idle-blink": {"cmd": "sleep 100000", "profile": {"blinkingCursor": True}},
    # Continuous full-speed output.
    "scroll": {"cmd": "while :; do seq 1 200000; done", "profile": {"blinkingCursor": False}},
    # Small updates on the first and last line, 20 times a second.
    "edges": {
        "cmd": "while :; do printf '\\033[1;1H%s\\033[999;1H%s' \"$(date +%N)\" \"$(date +%N)\"; sleep 0.05; done",
        "profile": {"blinkingCursor": False},
    },
    # Ten real key presses a second, echoed by the terminal.
    "typing": {"cmd": "cat", "profile": {"blinkingCursor": False}, "env": {"CRT_BENCH_KEYS": "10"}},
    # States of the rate policy (only differ from "idle-blink" with the policy on).
    "on-battery": {"cmd": "sleep 100000", "profile": {"blinkingCursor": True},
                   "env": {"CRT_BENCH_BATTERY": "1"}},
    "idle-timeout": {"cmd": "sleep 100000", "profile": {"blinkingCursor": True},
                     "settings": {"idleTimeout": 2}},
    "idle-stopped": {"cmd": "sleep 100000", "profile": {"blinkingCursor": True},
                     "settings": {"idleTimeout": 2, "effectsFpsIdle": 0}},
}
# Upper bounds for shader experiments: the same idle screen with an effect off.
WORKLOADS["idle-noburn"] = {"cmd": "sleep 100000", "profile": {"blinkingCursor": False, "burnIn": 0}}
WORKLOADS["idle-noframe"] = {"cmd": "sleep 100000",
                             "profile": {"blinkingCursor": False, "frameSize": 0, "screenCurvature": 0,
                                         "ambientLight": 0, "frameShininess": 0}}
# Fixed amount of output, then the terminal exits: measures the time and CPU
# needed to get through it (reported as wall s and CPU s instead of rates).
WORKLOADS["burst-short"] = {"cmd": "seq 1 3000000", "until_exit": True,
                            "profile": {"blinkingCursor": False}}
WORKLOADS["burst-long"] = {
    "cmd": "seq -f '%060.0f some text to fill the rest of the line with' 1 500000",
    "until_exit": True, "profile": {"blinkingCursor": False},
}
DEFAULT_WORKLOADS = ["idle", "idle-blink", "scroll", "edges", "typing"]

FIELDS = [
    "config", "workload", "run", "valid", "fps", "gpu_ms_s", "gpu_ms_frame", "cpu_ms_s",
    "shell_gpu_ms_s", "pkg_w", "gpu_w", "gpu_mhz", "rss_mb", "gpu_mem_mb", "width", "height",
    "wall_s", "cpu_s", "load_cpu_ms_s",
]


def rapl_domains():
    """Map RAPL domain name -> energy counter path ("package-0", "uncore" = GPU)."""
    domains = {}
    for path in glob.glob("/sys/class/powercap/intel-rapl:*"):
        try:
            with open(os.path.join(path, "name")) as f:
                name = f.read().strip()
            with open(os.path.join(path, "energy_uj")) as f:
                f.read()
        except OSError:
            continue
        domains.setdefault(name, os.path.join(path, "energy_uj"))
    return domains


def read_energy(domains):
    energy = {}
    for name, path in domains.items():
        with open(path) as f:
            energy[name] = int(f.read())
    return energy


def watts(domains, before, after, elapsed, name):
    if name not in domains:
        return ""
    delta = after[name] - before[name]
    if delta < 0:  # counter wrapped
        with open(os.path.join(os.path.dirname(domains[name]), "max_energy_range_uj")) as f:
            delta += int(f.read())
    return round(delta / 1e6 / elapsed, 2)


class GpuClock(threading.Thread):
    """Samples the actual GPU frequency (Intel) while a measurement runs."""

    def __init__(self):
        super().__init__(daemon=True)
        paths = glob.glob("/sys/class/drm/card*/gt_act_freq_mhz")
        self.path = paths[0] if paths else None
        self.samples = []
        self.stop = threading.Event()

    def run(self):
        while self.path and not self.stop.wait(0.1):
            try:
                with open(self.path) as f:
                    self.samples.append(int(f.read()))
            except (OSError, ValueError):
                return

    def finish(self):
        self.stop.set()
        return round(sum(self.samples) / len(self.samples)) if self.samples else ""


def gpu_counters(pid):
    """Return (engine_ns, resident_kib) summed over the DRM clients of a process."""
    clients = {}
    for path in glob.glob(f"/proc/{pid}/fdinfo/*"):
        try:
            with open(path) as f:
                text = f.read()
        except OSError:
            continue
        match = re.search(r"^drm-client-id:\s*(\d+)", text, re.M)
        if not match:
            continue
        engine_ns = sum(int(v) for v in re.findall(r"^drm-engine-\w+:\s*(\d+) ns", text, re.M))
        resident = sum(int(v) for v in re.findall(r"^drm-resident-\w+:\s*(\d+) KiB", text, re.M))
        clients[match.group(1)] = (engine_ns, resident)
    return (sum(c[0] for c in clients.values()), sum(c[1] for c in clients.values()))


def cpu_ticks(pid):
    with open(f"/proc/{pid}/stat") as f:
        fields = f.read().rsplit(")", 1)[1].split()
    return int(fields[11]) + int(fields[12])  # utime + stime


def workload_ticks(pid):
    """CPU time of everything running inside the terminal (its descendants)."""
    stats = {}
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            with open(f"/proc/{entry}/stat") as f:
                fields = f.read().rsplit(")", 1)[1].split()
        except OSError:
            continue
        # parent, then own time plus the time of the children it has reaped
        stats[int(entry)] = (int(fields[1]), sum(int(v) for v in fields[11:15]))
    total = 0
    for child, (parent, ticks) in stats.items():
        while parent in stats and parent != pid:
            parent = stats[parent][0]
        if parent == pid:
            total += ticks
    return total


def rss_kib(pid):
    with open(f"/proc/{pid}/status") as f:
        for line in f:
            if line.startswith("VmRSS:"):
                return int(line.split()[1])
    return 0


def compositor_pid():
    try:
        out = subprocess.run(["pgrep", "-u", str(os.getuid()), "-x", "gnome-shell"],
                             capture_output=True, text=True).stdout.split()
        return int(out[0]) if out else None
    except (OSError, ValueError):
        return None


def prepare_data_home(tmp, profile_overrides, settings_overrides):
    """Copy the user's settings into tmp and apply overrides to the copy."""
    real_home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    src = os.path.join(real_home, "cool-retro-term")
    dst = os.path.join(tmp, "cool-retro-term")
    if os.path.isdir(src):
        shutil.copytree(src, dst)
    # User fonts are looked up through XDG_DATA_HOME as well.
    fonts = os.path.join(real_home, "fonts")
    if os.path.isdir(fonts):
        os.symlink(fonts, os.path.join(tmp, "fonts"))

    for ini in glob.glob(os.path.join(dst, "cool-retro-term/QML/OfflineStorage/Databases/*.ini")):
        with open(ini) as f:
            if "Name=coolretroterm2" not in f.read():
                continue
        db = sqlite3.connect(ini[:-4] + ".sqlite")
        for key, overrides in (("_CURRENT_PROFILE", profile_overrides),
                               ("_CURRENT_SETTINGS", settings_overrides)):
            row = db.execute("SELECT value FROM settings WHERE setting=?", (key,)).fetchone()
            if not row or not overrides:
                continue
            value = json.loads(row[0])
            value.update(overrides)
            db.execute("UPDATE settings SET value=? WHERE setting=?", (json.dumps(value), key))
        db.commit()
        db.close()


class BenchLog(threading.Thread):
    """Collects the CRTBENCH lines the app prints once per second."""

    def __init__(self, stream):
        super().__init__(daemon=True)
        self.stream = stream
        self.records = []
        self.other = []

    def run(self):
        for raw in self.stream:
            line = raw.decode(errors="replace").rstrip()
            if line.startswith("CRTBENCH "):
                rec = dict(kv.split("=") for kv in line.split()[1:])
                rec = {k: int(v) for k, v in rec.items()}
                rec["wall"] = time.monotonic()
                self.records.append(rec)
            elif line:
                self.other.append(line)


def run_off(args, config, workload):
    """Reference: sample the power counters without launching anything."""
    domains = rapl_domains()
    clock = GpuClock()
    clock.start()
    t0 = time.monotonic()
    energy0 = read_energy(domains)
    time.sleep(args.warmup + args.sample)
    elapsed = time.monotonic() - t0
    energy1 = read_energy(domains)
    row = dict.fromkeys(FIELDS, "")
    row.update(config=config, workload=workload, valid=1,
               pkg_w=watts(domains, energy0, energy1, elapsed, "package-0"),
               gpu_w=watts(domains, energy0, energy1, elapsed, "uncore"),
               gpu_mhz=clock.finish())
    return row


def run_until_exit(cmd, env, cwd, config, workload, timeout=300):
    """Run a workload that ends by itself; report elapsed time and CPU time."""
    start = time.monotonic()
    proc = subprocess.Popen(cmd, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            cwd=cwd)
    watchdog = threading.Timer(timeout, proc.kill)
    watchdog.start()
    try:
        # rusage of the process itself: the shell and its commands are not included.
        _, status, usage = os.wait4(proc.pid, 0)
    finally:
        watchdog.cancel()
    proc.returncode = os.waitstatus_to_exitcode(status)
    row = dict.fromkeys(FIELDS, "")
    row.update(config=config, workload=workload, valid=int(proc.returncode == 0),
               wall_s=round(time.monotonic() - start, 2),
               cpu_s=round(usage.ru_utime + usage.ru_stime, 2))
    return row


def run_once(args, config, workload):
    if config == "off":
        return run_off(args, config, workload)
    _, _, fps_lock = config.partition("@")
    spec = WORKLOADS[workload]

    with tempfile.TemporaryDirectory(prefix="crt-bench-") as tmp:
        prepare_data_home(tmp, spec.get("profile", {}), spec.get("settings", {}))
        env = dict(os.environ)
        for name in ("CRT_BENCH_FPS", "CRT_BENCH_KEYS", "CRT_BENCH_BATTERY", "CRT_BENCH_GRAB", "CRT_BENCH_GRAB_MS"):
            env.pop(name, None)
        env.update(XDG_DATA_HOME=tmp, CRT_STANDALONE="1", CRT_BENCH="1")
        env.update(spec.get("env", {}))
        if fps_lock:
            env["CRT_BENCH_FPS"] = fps_lock

        cmd = [args.binary]
        if args.fullscreen:
            cmd.append("--fullscreen")
        cmd += ["-e", "sh", "-c", spec["cmd"]]

        if spec.get("until_exit"):
            return run_until_exit(cmd, env, tmp, config, workload)

        proc = subprocess.Popen(cmd, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                                cwd=tmp)
        log = BenchLog(proc.stderr)
        log.start()
        shell_pid = compositor_pid()
        try:
            time.sleep(args.warmup)
            if proc.poll() is not None:
                raise RuntimeError("app exited early:\n" + "\n".join(log.other[-20:]))

            domains = rapl_domains()
            clock = GpuClock()
            clock.start()
            t0 = time.monotonic()
            energy0 = read_energy(domains)
            gpu0, _ = gpu_counters(proc.pid)
            cpu0 = cpu_ticks(proc.pid)
            load0 = workload_ticks(proc.pid)
            shell0 = gpu_counters(shell_pid)[0] if shell_pid else 0

            time.sleep(args.sample)

            t1 = time.monotonic()
            energy1 = read_energy(domains)
            gpu_mhz = clock.finish()
            gpu1, gpu_mem = gpu_counters(proc.pid)
            cpu1 = cpu_ticks(proc.pid)
            load1 = workload_ticks(proc.pid)
            shell1 = gpu_counters(shell_pid)[0] if shell_pid else 0
            rss = rss_kib(proc.pid)
        finally:
            proc.send_signal(signal.SIGTERM)
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()

    elapsed = t1 - t0
    window = [r for r in log.records if t0 - 0.5 <= r["wall"] <= t1 + 0.5]
    fps = 0.0
    valid = False
    width = height = 0
    if len(window) >= 2:
        first, last = window[0], window[-1]
        fps = (last["frames"] - first["frames"]) * 1000.0 / max(1, last["ms"] - first["ms"])
        # Unfocused, the cursor does not blink and injected keys go nowhere;
        # not exposed, nothing is drawn at all.
        valid = all(r["exposed"] and r["active"] for r in window)
        width, height = last["width"], last["height"]

    gpu_ms_s = (gpu1 - gpu0) / 1e6 / elapsed
    return dict.fromkeys(FIELDS, "") | {
        "config": config,
        "workload": workload,
        "valid": int(valid),
        "fps": round(fps, 1),
        "gpu_ms_s": round(gpu_ms_s, 1),
        "gpu_ms_frame": round(gpu_ms_s / fps, 3) if fps > 0 else "",
        "cpu_ms_s": round((cpu1 - cpu0) * 1000.0 / CLK_TCK / elapsed, 1),
        "shell_gpu_ms_s": round((shell1 - shell0) / 1e6 / elapsed, 1),
        "load_cpu_ms_s": round((load1 - load0) * 1000.0 / CLK_TCK / elapsed, 1),
        "pkg_w": watts(domains, energy0, energy1, elapsed, "package-0"),
        "gpu_w": watts(domains, energy0, energy1, elapsed, "uncore"),
        "gpu_mhz": gpu_mhz,
        "rss_mb": round(rss / 1024, 1),
        "gpu_mem_mb": round(gpu_mem / 1024, 1),
        "width": width,
        "height": height,
    }


def mean(values):
    values = [v for v in values if v != ""]
    return sum(values) / len(values) if values else None


def write_markdown(path, rows, baseline):
    metrics = [("fps", "frames/s"), ("gpu_ms_s", "GPU ms/s"), ("gpu_ms_frame", "GPU ms/frame"),
               ("cpu_ms_s", "CPU ms/s"), ("shell_gpu_ms_s", "compositor GPU ms/s"),
               ("load_cpu_ms_s", "workload CPU ms/s"),
               ("pkg_w", "package W"), ("gpu_w", "GPU W"), ("gpu_mhz", "GPU MHz"),
               ("rss_mb", "RSS MB"), ("gpu_mem_mb", "GPU mem MB"),
               ("wall_s", "wall s"), ("cpu_s", "CPU s")]
    configs = list(dict.fromkeys(r["config"] for r in rows))
    workloads = list(dict.fromkeys(r["workload"] for r in rows))

    def cell(config, workload, key):
        return mean([r[key] for r in rows
                     if r["config"] == config and r["workload"] == workload and r["valid"]])

    lines = ["# cool-retro-term benchmark", ""]
    sized = [r for r in rows if r.get("width")]
    if sized:
        lines += [f"Window: {sized[-1]['width']}x{sized[-1]['height']} px. "
                  "1000 ms/s = one GPU engine (or one CPU core) fully busy. "
                  "Power is for the whole computer, GPU W for the integrated GPU. "
                  f"Percentages are relative to `{baseline}`.", ""]
    for workload in workloads:
        # Only the columns this workload has values for.
        shown = [(key, label) for key, label in metrics
                 if any(cell(config, workload, key) is not None for config in configs)]
        lines += [f"## {workload}", "",
                  "| config | " + " | ".join(label for _, label in shown) + " |",
                  "|---|" + "---:|" * len(shown)]
        for config in configs:
            cells = []
            for key, _ in shown:
                value = cell(config, workload, key)
                if value is None:
                    cells.append("n/a")
                    continue
                precise = ("gpu_ms_frame", "pkg_w", "gpu_w", "wall_s", "cpu_s")
                text = f"{value:.2f}" if key in precise else f"{value:.1f}"
                base = cell(baseline, workload, key)
                if config != baseline and base and key not in ("fps", "gpu_mhz"):
                    text += f" ({(value - base) / base * 100:+.0f}%)"
                cells.append(text)
            lines.append(f"| `{config}` | " + " | ".join(cells) + " |")
        lines.append("")
    with open(path, "w") as f:
        f.write("\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--binary", default=os.path.join(REPO, "build", "cool-retro-term"))
    parser.add_argument("--out", default=os.path.join(REPO, "bench"))
    parser.add_argument("--name", default="results", help="basename of the output files")
    parser.add_argument("--configs", default="app")
    parser.add_argument("--workloads", default=",".join(DEFAULT_WORKLOADS))
    parser.add_argument("--baseline", default=None,
                        help="configuration the percentages refer to (default: the first)")
    parser.add_argument("--warmup", type=float, default=5.0)
    parser.add_argument("--sample", type=float, default=12.0)
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument("--fullscreen", action="store_true")
    args = parser.parse_args()

    configs = args.configs.split()
    for config in configs:
        if config != "off" and config.partition("@")[0] != "app":
            parser.error(f"unknown configuration {config!r}; use app, app@<fps> or off")
    if args.baseline is None:
        args.baseline = configs[0]
    workloads = [w.strip() for w in args.workloads.split(",") if w.strip()]
    for workload in workloads:
        if workload not in WORKLOADS:
            parser.error(f"unknown workload {workload!r}; choose from {', '.join(WORKLOADS)}")

    os.makedirs(args.out, exist_ok=True)
    csv_path = os.path.join(args.out, args.name + ".csv")
    md_path = os.path.join(args.out, args.name + ".md")

    rows = []
    total = len(configs) * len(workloads) * args.repeat
    done = 0
    with open(csv_path, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        for run in range(args.repeat):
            for workload in workloads:
                for config in configs:
                    done += 1
                    row = run_once(args, config, workload)
                    row["run"] = run
                    rows.append(row)
                    writer.writerow(row)
                    f.flush()
                    summary = (f"wall={row['wall_s']} s cpu={row['cpu_s']} s" if row.get("wall_s", "") != ""
                               else f"fps={row['fps']:<6} gpu={row['gpu_ms_s']:<6} ms/s "
                                    f"cpu={row['cpu_ms_s']:<6} ms/s power={row['pkg_w']} W "
                                    f"gpu={row['gpu_w']} W")
                    print(f"[{done}/{total}] {config:<22} {workload:<12} " + summary
                          + ("" if row["valid"] else "  INVALID (window lost focus or was hidden)"),
                          flush=True)
                    write_markdown(md_path, rows, args.baseline)
    print(f"\nWrote {csv_path}\n      {md_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
