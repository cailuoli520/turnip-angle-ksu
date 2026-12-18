#!/usr/bin/env python3
"""Resolve upstream revisions and decide whether a new module build is needed."""

import datetime
import json
import os
import subprocess
import sys
import urllib.request


def run(cmd, check=True):
    p = subprocess.run(cmd, text=True, capture_output=True)
    if check and p.returncode != 0:
        raise RuntimeError(f"command failed ({p.returncode}): {' '.join(cmd)}\n{p.stderr}")
    return p.stdout.strip()


def ls_remote(url, ref):
    out = run(["git", "ls-remote", url, ref])
    return out.split()[0]


def write_output(**values):
    path = os.environ.get("GITHUB_OUTPUT")
    lines = [f"{k}={v}" for k, v in values.items()]
    if path:
        with open(path, "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    for line in lines:
        print(line)


def main():
    repo = os.environ["GITHUB_REPOSITORY"]
    runner_temp = os.environ["RUNNER_TEMP"]
    force = os.environ.get("FORCE", "false").lower() == "true"

    turnip_rev = os.environ.get("INPUT_TURNIP_REV", "").strip() or ls_remote(
        "https://github.com/LFRon/Turnip-Enhanced.git", "refs/heads/main")
    angle_rev = os.environ.get("INPUT_ANGLE_REV", "").strip() or ls_remote(
        "https://chromium.googlesource.com/angle/angle", "refs/heads/main")
    if len(turnip_rev) < 7 or len(angle_rev) < 7:
        raise SystemExit(f"failed to resolve revisions: turnip={turnip_rev!r} angle={angle_rev!r}")

    module_commit = run(["git", "rev-parse", "HEAD"])
    date = datetime.datetime.now(datetime.timezone.utc).strftime("%Y.%m.%d")
    run_number = os.environ.get("GITHUB_RUN_NUMBER", "0")
    version = f"{date}-t{turnip_rev[:9]}-a{angle_rev[:9]}.{run_number}"
    tag = f"v{version}"
    version_code = int(datetime.datetime.now(datetime.timezone.utc).timestamp() // 60)
    update_json = f"https://github.com/{repo}/releases/latest/download/update.json"

    prev_turnip_rev = ""
    prev_angle_rev = ""
    prev_version = ""
    prev_module_commit = ""
    same_as_previous = False
    try:
        latest_raw = run(["gh", "api", f"repos/{repo}/releases/latest"])
        latest = json.loads(latest_raw)
        prev_url = next((a["browser_download_url"] for a in latest.get("assets", [])
                         if a.get("name") == "build-info.json"), "")
        if prev_url:
            req = urllib.request.Request(prev_url, headers={"User-Agent": "turnip-angle-ksu-build"})
            with urllib.request.urlopen(req, timeout=30) as resp:
                prev = json.load(resp)
            prev_turnip_rev = prev.get("turnip_rev", "") or ""
            prev_angle_rev = prev.get("angle_rev", "") or ""
            prev_version = prev.get("version", "") or ""
            prev_module_commit = prev.get("module_commit", "") or ""
            if (prev_turnip_rev == turnip_rev and
                    prev_angle_rev == angle_rev and
                    prev_module_commit == module_commit):
                same_as_previous = True
    except Exception as exc:  # no releases yet or lookup failed: build
        print(f"previous release check skipped: {exc}", file=sys.stderr)

    build = force or not same_as_previous

    write_output(
        turnip_rev=turnip_rev,
        angle_rev=angle_rev,
        module_commit=module_commit,
        version=version,
        tag=tag,
        version_code=version_code,
        update_json=update_json,
        prev_turnip_rev=prev_turnip_rev,
        prev_angle_rev=prev_angle_rev,
        prev_version=prev_version,
        prev_module_commit=prev_module_commit,
        build="true" if build else "false",
    )
    print(f"decision: build={build} turnip={turnip_rev[:9]} angle={angle_rev[:9]} version={version}")


if __name__ == "__main__":
    main()
