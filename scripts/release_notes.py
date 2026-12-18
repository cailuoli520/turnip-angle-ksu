#!/usr/bin/env python3
"""Generate Chinese release notes for Turnip+ANGLE module releases."""

import datetime
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request

TURNIP_REPO = "LFRon/Turnip-Enhanced"
ANGLE_URL = "https://chromium.googlesource.com/angle/angle"
MAX_COMMITS = 12
UA = "turnip-angle-ksu-build"

CATEGORY_PATTERNS = [
    ("修复", r"\b(fix|fixes|fixed|fixup|bug|crash|hang|deadlock|leak|regression|revert|wrong|fail|failed|failure|error|corrupt|broken|avoid|workaround|work around|recovery|resolve|prevent|suppress|flake|flaky)\b"),
    ("新增", r"\b(add|adds|added|support|supports|implement|implements|enable|enables|introduce|port|ports|integrate|initial)\b"),
    ("改进", r"\b(improve|improves|optimiz\w*|perf|performance|faster|speed|reduce|reduces|accelerat\w*|bandwidth|latency|use|using|switch|replace|refactor)\b"),
    ("更新", r"\b(roll|update|updates|updated|bump|upgrade|sync|import|imports|revision|revisions|version|reland|autoroll)\b"),
    ("调整", r"\b(remove|removes|delete|drop|disable|disables|cleanup|rename|move|guard)\b"),
]

SUBSYSTEM_RE = re.compile(r"^([A-Za-z][A-Za-z0-9_./+-]{0,32}):\s*(.+)$")
ROLL_RE = re.compile(
    r"^(Manual\s+)?roll\s+(.+?)\s+from\s+([0-9a-fA-F]{7,40})\s+to\s+([0-9a-fA-F]{7,40})"
    r"(?:\s+\((\d+)\s+revisions?\))?\.?$",
    re.IGNORECASE,
)
ROLL_TO_RE = re.compile(
    r"^(Manual\s+)?roll\s+(.+?)\s+to\s+([0-9a-fA-F]{7,40})(?:\s+\((\d+)\s+revisions?\))?\.?$",
    re.IGNORECASE,
)
RELAND_RE = re.compile(r"^Reland\s+\"(.+)\"\s*$")
REVERT_RE = re.compile(r"^Revert\s+\"(.+)\"\s*$")

# 少量图形/测试术语先替换，避免机器翻译翻错（如 Port→端口、flake→剥落）。
PRE_PATTERNS = [
    (r"\bPort\b", "移植"),
    (r"\bsamples?\b", "采样"),
    (r"\bflake\b", "偶发失败"),
    (r"\bflaky\b", "不稳定"),
]


def run(cmd, timeout=30):
    try:
        p = subprocess.run(cmd, text=True, capture_output=True, timeout=timeout)
        if p.returncode != 0:
            return None
        return p.stdout
    except Exception:
        return None


def first_line(message):
    for line in (message or "").splitlines():
        text = line.strip()
        if text:
            return text
    return ""


def classify(text):
    for label, pattern in CATEGORY_PATTERNS:
        if re.search(pattern, text, re.IGNORECASE):
            return label
    return "变更"


def fetch_turnip_commits(old, new):
    if not old or not new or old == new:
        return None, 0
    raw = run(["gh", "api", f"repos/{TURNIP_REPO}/compare/{old}...{new}"])
    if raw is None:
        return None, 0
    try:
        data = json.loads(raw)
    except Exception:
        return None, 0
    commits = []
    for item in data.get("commits", []):
        sha = (item.get("sha") or "")[:9]
        msg = first_line(item.get("commit", {}).get("message", ""))
        if msg:
            commits.append((sha, msg))
    total = int(data.get("total_commits") or len(commits))
    commits.reverse()  # newest first
    return commits, total


def fetch_angle_commits(old, new):
    if not old or not new or old == new:
        return None, 0
    url = f"{ANGLE_URL}/+log/{old}..{new}?format=JSON"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode("utf-8", "replace")
    except Exception:
        return None, 0
    if raw.startswith(")]}'"):
        raw = raw[4:].lstrip()
    try:
        data = json.loads(raw)
    except Exception:
        return None, 0
    commits = []
    for item in data.get("log", []):
        sha = (item.get("commit") or "")[:9]
        msg = first_line(item.get("message", ""))
        if msg:
            commits.append((sha, msg))
    return commits, len(commits)


def _fetch_json(url, timeout=25):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", "replace"))


def _flatten_google_item(item):
    if isinstance(item, list):
        if item and isinstance(item[0], list):
            return "".join(str(x[0]) for x in item if x)
        return "".join(str(x) for x in item)
    return str(item)


def _google_batch(texts):
    params = [("client", "dict-chrome-ex"), ("sl", "en"), ("tl", "zh-CN")]
    params.extend(("q", text) for text in texts)
    url = "https://clients5.google.com/translate_a/t?" + urllib.parse.urlencode(params)
    data = _fetch_json(url)
    if isinstance(data, list) and len(data) == len(texts):
        return [_flatten_google_item(item) for item in data]
    return None


def _google_single(text):
    params = [("client", "dict-chrome-ex"), ("sl", "en"), ("tl", "zh-CN"), ("q", text)]
    url = "https://clients5.google.com/translate_a/t?" + urllib.parse.urlencode(params)
    data = _fetch_json(url)
    if isinstance(data, list) and data:
        return _flatten_google_item(data[0])
    return ""


def _mymemory_single(text):
    url = "https://api.mymemory.translated.net/get?" + urllib.parse.urlencode({
        "q": text,
        "langpair": "en|zh-CN",
    })
    data = _fetch_json(url)
    return ((data.get("responseData") or {}).get("translatedText") or "").strip()


def preprocess_en(text):
    for pattern, repl in PRE_PATTERNS:
        text = re.sub(pattern, repl, text)
    return text


def polish_zh(text):
    text = re.sub(r"\s+", " ", (text or "").strip())
    for wrong, right in (
        ("管道", "管线"),
        ("包装", "打包"),
        ("栅栏", "fence"),
        ("围栏", "fence"),
        ("篱笆", "fence"),
        ("信号灯", "信号量"),
        ("演示", "呈现"),
        ("剥落", "偶发失败"),
        ("滚动", "更新"),
        ("重新登陆", "重新提交"),
    ):
        text = text.replace(wrong, right)
    text = re.sub(r"^(还原|恢复)[：:]\s*", "回滚：", text)
    return text


def translate_texts(texts):
    """Translate English commit subjects to Chinese; fall back gracefully."""
    unique = [t for t in dict.fromkeys(texts) if t.strip()]
    result = {}
    pending = []
    for i in range(0, len(unique), 8):
        chunk = unique[i:i + 8]
        got = None
        prepared = [preprocess_en(t) for t in chunk]
        for attempt in range(2):
            try:
                got = _google_batch(prepared)
                if got and len(got) == len(chunk):
                    break
            except Exception as exc:
                print(f"translate batch attempt {attempt + 1} failed: {exc}", file=sys.stderr)
            got = None
            if attempt == 0:
                time.sleep(1.5)
        if got and len(got) == len(chunk):
            for src, zh in zip(chunk, got):
                result[src] = polish_zh(zh) or src
        else:
            pending.extend(chunk)
    for src in pending:
        prepared = preprocess_en(src)
        zh = ""
        try:
            zh = _google_single(prepared)
        except Exception:
            pass
        if not zh:
            try:
                zh = _mymemory_single(prepared)
            except Exception:
                pass
        result[src] = polish_zh(zh) or src
        time.sleep(0.3)
    return result


def prepare_entry(msg):
    text = first_line(msg)
    if not text:
        return None
    m = ROLL_RE.match(text)
    if m:
        manual, name, old, new, revs = m.groups()
        verb = "手动更新" if manual else "更新"
        zh = f"{verb} {name}：{old[:12]} → {new[:12]}"
        if revs:
            zh += f"（{revs} 个提交）"
        return {"category": "更新", "prefix": "", "fixed_zh": zh}
    m = ROLL_TO_RE.match(text)
    if m:
        manual, name, new, revs = m.groups()
        verb = "手动更新" if manual else "更新"
        zh = f"{verb} {name} 至 {new[:12]}"
        if revs:
            zh += f"（{revs} 个提交）"
        return {"category": "更新", "prefix": "", "fixed_zh": zh}
    m = RELAND_RE.match(text)
    if m:
        return {"category": "新增", "prefix": "", "translate": m.group(1), "kind": "重新提交"}
    m = REVERT_RE.match(text)
    if m:
        return {"category": "修复", "prefix": "", "translate": m.group(1), "kind": "回滚"}
    m = SUBSYSTEM_RE.match(text)
    if m:
        prefix, body = m.group(1), m.group(2)
        return {"category": classify(text), "prefix": prefix, "translate": body}
    return {"category": classify(text), "prefix": "", "translate": text}


def render_entry(entry, zhmap):
    if entry.get("fixed_zh"):
        body = entry["fixed_zh"]
    else:
        body = zhmap.get(entry["translate"], entry["translate"])
        if entry.get("kind"):
            body = f"{entry['kind']}：{body}"
    if entry.get("prefix"):
        return f"**{entry['category']}** · `{entry['prefix']}`：{body}"
    return f"**{entry['category']}**：{body}"


def append_upstream(lines, label, old, new, fetch, compare_url):
    if not old:
        lines.append(f"- **{label}**：`{new[:9]}`（首次构建）")
        return False
    if old == new:
        lines.append(f"- **{label}**：无变化（`{new[:9]}`）")
        return False
    commits, total = fetch(old, new)
    if not commits:
        lines.append(f"- **{label}**：`{old[:9]}` → `{new[:9]}`（[查看提交对比]({compare_url})）")
        return True
    total = total or len(commits)
    lines.append(f"- **{label}**：`{old[:9]}` → `{new[:9]}`（共 {total} 个提交，[查看对比]({compare_url})）")
    picked = []
    for sha, msg in commits[:MAX_COMMITS]:
        entry = prepare_entry(msg)
        if entry:
            picked.append((sha, entry))
    zhmap = translate_texts([e["translate"] for _, e in picked if e.get("translate")])
    for sha, entry in picked:
        lines.append(f"  - `{sha}` {render_entry(entry, zhmap)}")
    if total > MAX_COMMITS:
        lines.append(f"  - …其余 {total - MAX_COMMITS} 个提交见对比链接")
    return True


def main():
    out_root = os.environ["OUT_ROOT"]
    version = os.environ["VERSION"]
    version_code = os.environ["VERSION_CODE"]
    turnip_rev = os.environ["TURNIP_REV"]
    angle_rev = os.environ["ANGLE_REV"]
    turnip_version = os.environ["TURNIP_VERSION"]
    angle_version = os.environ["ANGLE_VERSION"]
    zip_sha = os.environ["ZIP_SHA"]
    zip_size = os.environ.get("ZIP_SIZE", "")
    prev_turnip = os.environ.get("PREV_TURNIP_REV", "").strip()
    prev_angle = os.environ.get("PREV_ANGLE_REV", "").strip()

    lines = []
    lines.append(f"## Turnip+ANGLE 模块更新 `{version}`")
    lines.append("")
    lines.append("### 更新内容")
    lines.append("")
    lines.append("> 以下上游提交说明为自动中文翻译，按提交类型标注为修复 / 改进 / 新增 / 更新 / 调整 / 变更，技术名词保留英文；完整改动请查看对比链接。")
    lines.append("")
    turnip_changed = append_upstream(
        lines,
        "Turnip-Enhanced",
        prev_turnip,
        turnip_rev,
        fetch_turnip_commits,
        f"https://github.com/{TURNIP_REPO}/compare/{prev_turnip}...{turnip_rev}",
    )
    angle_changed = append_upstream(
        lines,
        "ANGLE",
        prev_angle,
        angle_rev,
        fetch_angle_commits,
        f"{ANGLE_URL}/+log/{prev_angle}..{angle_rev}",
    )
    if not turnip_changed and not angle_changed:
        lines.append("- 本次上游仓库没有新提交，为模块脚本/构建配置更新。")

    lines.append("")
    lines.append("### 改进点")
    lines.append("")
    lines.append("- **统一模块**：将 Turnip-Enhanced、ANGLE 与 HWUI Vulkan 属性合并为单一 `Turnip+ANGLE` 模块，不再需要分别安装 Turnip / ANGLE 两个模块。")
    lines.append("- **ANGLE 启用方式**：改用 `persist.graphics.egl=angle` 全局启用 ANGLE（`system.prop`、`customize.sh`、`service.sh` 三处保证），并自动清理冲突的 `angle_gl_driver_all_angle` 与 `angle_debug_package`。")
    lines.append("- **HWUI Vulkan 属性**：`system.prop` 内置 `ro.hardware.vulkan=adreno`、`ro.hwui.use_vulkan=true`、`debug.hwui.renderer=skiavk`、`debug.renderengine.backend=skiavkthreaded`、`debug.hwui.vulkan.auto_detect_features=true`、`debug.stagefright.renderengine.backend=threaded`。")
    lines.append("- **兼容元模块挂载**：`post-fs-data.sh` / `post-mount.sh` / `service.sh` 会检测文件是否已挂载，已挂载时自动跳过，不重复 bind；卸载时清理挂载并恢复默认 EGL 选择。")
    lines.append("- **在线更新**：`module.prop` 内置 `updateJson`，KernelSU / Magisk 模块页可直接检查并安装新版本；仓库每 4 小时检查上游 `main` 更新并自动构建发布。")

    now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    lines.append("")
    lines.append("### 版本信息")
    lines.append("")
    lines.append("| 项目 | 内容 |")
    lines.append("| --- | --- |")
    lines.append(f"| 模块版本 | `{version}`（versionCode `{version_code}`） |")
    lines.append(f"| Turnip-Enhanced | `{turnip_rev}`<br>`{turnip_version}` |")
    lines.append(f"| ANGLE | `{angle_rev}`<br>`{angle_version}` |")
    size_part = f"<br>{int(zip_size)} 字节" if zip_size else ""
    lines.append(f"| 模块包 | `turnip-angle-ksu.zip`<br>sha256: `{zip_sha}`{size_part} |")
    lines.append(f"| 构建时间 | {now} |")

    lines.append("")
    lines.append("### 安装方法")
    lines.append("")
    lines.append("1. 如已安装旧版 `turnip`、`angle-latest` 或旧 `turnip-angle` 模块，请先卸载，避免重复挂载。")
    lines.append("2. 在 KernelSU / Magisk 中安装 `turnip-angle-ksu.zip`。")
    lines.append("3. 重启设备；模块会在开机后自动设置 `persist.graphics.egl=angle` 并清理冲突设置。")
    lines.append("4. 后续可在模块页点击「检查更新」获取新版本。")

    lines.append("")
    lines.append("### 注意事项")
    lines.append("")
    lines.append("- 仅面向 ARM64 Android + Adreno GPU；ANGLE 库为 arm64-v8a。")
    lines.append("- 模块会清理 `angle_gl_driver_all_angle` 与 `angle_debug_package` 全局设置；如其他模块依赖这两个值请留意。")
    lines.append("- 若使用 KernelSU 元模块负责挂载，本模块的挂载脚本会幂等跳过，不会重复 bind。")

    with open(os.path.join(out_root, "release-notes.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote release-notes.md")


if __name__ == "__main__":
    main()
