#!/usr/bin/env python3
"""Read existing Alpha 3 reports. Does not contact or modify the VM."""
import json
import statistics
import sys
from pathlib import Path

def read(path):
    with path.open(encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError(f"Unexpected root object: {path.name}")
    return data

def rows(data, key):
    v = data.get(key)
    if v is None:
        return []
    return v if isinstance(v, list) else [v]

def fmt(v):
    if v is None or v == "":
        return "(absent)"
    if isinstance(v, dict):
        for k in ("Name", "name", "Value", "value", "value__"):
            if k in v and not isinstance(v[k], (dict, list)):
                return str(v[k])
        return json.dumps(v, ensure_ascii=False, separators=(",", ":"))
    if isinstance(v, list):
        return ", ".join(fmt(x) for x in v) or "(empty)"
    return str(v)

def line(row, keys):
    return " | ".join(f"{k}={fmt(row.get(k))}" for k in keys)

def mean(data, key):
    values = [r[key] for r in rows(data, "Samples")
              if isinstance(r, dict) and isinstance(r.get(key), (float, int))]
    if len(values) != 3:
        raise ValueError(f"Expected three numeric samples for {key}")
    return statistics.mean(values)

def shell_count(data):
    return sum(str(p.get("ProcessName", "")).lower() == "explorer"
               for p in rows(data, "Processes"))

def service_map(data):
    return {s["Name"]: (fmt(s.get("StartMode")), fmt(s.get("State")))
            for s in rows(data, "Services") if s.get("Name")}

def compare(before, after):
    print("=== BEFORE / AFTER (existing observations; workloads not controlled) ===")
    for k in ("UsedMiB", "CommittedMiB", "AvailableMiB", "CPUPercent", "ProcessCount"):
        b, a = mean(before, k), mean(after, k)
        print(f"{k:18s} {b:9.1f} -> {a:9.1f} | delta {a-b:+.1f}")
    print(f"Explorer process count: {shell_count(before)} -> {shell_count(after)}")
    print("=== SHELL CONFIGURATION ===")
    for k in ("WinlogonShell", "UserWinlogonShell", "UserShell",
              "FolderOpenCommand", "DirectoryOpenCommand"):
        print(f"{k}: {fmt(after.get(k))}")
    print("=== SHELL / RELATED PROCESS DETAILS ===")
    for p in rows(after, "ShellDetails"):
        print(line(p, ("Name", "PID", "ParentPID", "ParentName", "Session",
                       "Path", "CommandLine", "CreationDate")))
    print("=== RELEVANT AUTOSTART ===")
    terms = ("explorer", "onedrive", "edge", "widget", "crossdevice", "winrust",
             "topbar", "rs-shell", "reshell")
    for p in rows(after, "StartupCommands"):
        if any(t in str(p.get("Command", "")).lower() for t in terms):
            print(line(p, ("Name", "Command", "Location")))
    print("=== RELEVANT SCHEDULED TASKS ===")
    for p in rows(after, "RelevantTasks"):
        print(line(p, ("TaskPath", "TaskName", "State", "Actions")))
    print("=== SERVICE START MODE CHANGES ===")
    b, a = service_map(before), service_map(after)
    changes = 0
    for name in sorted(b.keys() | a.keys()):
        old, new = b.get(name), a.get(name)
        if old is None or new is None or old[0] != new[0]:
            changes += 1
            print(f"{name}: {old} -> {new}")
    if not changes:
        print("(none detected)")
    print("=== SECURITY ===")
    for k in ("DefenderAV", "DefenderRealtime", "Firewall",
              "DefenderExclusions", "DeviceGuard"):
        print(f"{k}: before={fmt(before.get(k))}; after={fmt(after.get(k))}")
    print("=== END REPORT; parent PID may have been reused; launch origin not proven ===")

def main():
    reports = Path(__file__).resolve().parents[2] / "reports"
    before_path = reports / "alpha3-shell-before.json"
    candidates = sorted(reports.glob("alpha3-shell-after-*.json"),
                        key=lambda p: p.name, reverse=True)
    if not candidates:
        raise ValueError("No existing after report found")
    after_path = candidates[0]
    if after_path.stat().st_mtime < before_path.stat().st_mtime:
        raise ValueError("After report predates baseline")
    before, after = read(before_path), read(after_path)
    if "ShellDetails" not in after:
        raise ValueError("After report lacks the new process diagnostics")
    print(f"Baseline: {before_path.name}")
    print(f"After:    {after_path.name}")
    print(f"Capture time: {fmt(before.get('Time'))} -> {fmt(after.get('Time'))}")
    compare(before, after)

if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError) as e:
        print(f"STOP: {e}", file=sys.stderr)
        sys.exit(1)
