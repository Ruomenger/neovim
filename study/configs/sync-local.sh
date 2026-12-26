#!/usr/bin/env bash
# study/configs/sync-local.sh
# 在 study/configs/ 脱敏配置模板与仓库根目录本地开发配置（.vscode / .clice / AI 软链接）之间双向同步，
# 并提供提交前 Markdown 链接可达性与 $HOME 路径脱敏红线检查。

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STUDY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${STUDY_DIR}/.." && pwd)"

# 在沙箱或 su 环境下优先解析真实系统用户主目录，确保 --apply 展开正确的用户目录
REAL_HOME="${HOME}"
if command -v id >/dev/null 2>&1 && command -v dscl >/dev/null 2>&1; then
  CURRENT_USER="$(id -un 2>/dev/null || true)"
  if [[ -n "${CURRENT_USER}" ]]; then
    DSCL_HOME="$(dscl . -read "/Users/${CURRENT_USER}" NFSHomeDirectory 2>/dev/null | awk '{print $2}' || true)"
    if [[ -n "${DSCL_HOME}" && -d "${DSCL_HOME}" ]]; then
      REAL_HOME="${DSCL_HOME}"
    fi
  fi
fi

usage() {
  cat <<'EOF'
用法: ./study/configs/sync-local.sh <子命令>

子命令:
  --apply    将 study/configs/ 模板（展开 $HOME）同步至仓库根 .vscode/ 与 .clice/，
             并幂等恢复 AGENTS.override.md / GEMINI.md 软链接与 .git/info/exclude 忽略项
  --capture  将仓库根 .vscode/ 与 .clice/clice.local.toml 当前配置反向脱敏（替换为 $HOME）回收到 study/configs/
  --check    扫描 study/ 下全部文档与配置，校验相对链接/锚点有效且无本机绝对路径或 ~/ 混用
EOF
}

render_to_local() {
  local src="$1"
  local dst="$2"
  mkdir -p "$(dirname "${dst}")"
  SRC_PATH="${src}" DST_PATH="${dst}" HOME_VAL="${REAL_HOME}" python3 - <<'PY'
import os
from pathlib import Path

src = Path(os.environ["SRC_PATH"]).read_text(encoding="utf-8")
rendered = src.replace("$HOME", os.environ["HOME_VAL"])
Path(os.environ["DST_PATH"]).write_text(rendered, encoding="utf-8")
PY
}

sanitize_to_template() {
  local src="$1"
  local dst="$2"
  if [[ ! -f "${src}" ]]; then
    echo "跳过不存在的本地文件: ${src}" >&2
    return 0
  fi
  mkdir -p "$(dirname "${dst}")"
  SRC_PATH="${src}" DST_PATH="${dst}" HOME_VAL="${REAL_HOME}" REPO_VAL="${REPO_ROOT}" python3 - <<'PY'
import os
from pathlib import Path
import re

text = Path(os.environ["SRC_PATH"]).read_text(encoding="utf-8")
repo_val = os.environ["REPO_VAL"].rstrip("/")
home_val = os.environ["HOME_VAL"].rstrip("/")

if repo_val:
    text = text.replace(repo_val, "${workspaceFolder}")
if home_val:
    text = text.replace(home_val, "$HOME")

# 兜底脱敏任何 /Users/<username> 路径与注释中的本机 /Volumes/... 挂载备注
text = re.sub(r"/Users/[^/\s\"')]+", "$HOME", text)
text = re.sub(r"（参考\s+/Volumes/[^）]+）", "", text)
text = text.replace("~/.config/nvim", "$HOME/.config/nvim")

Path(os.environ["DST_PATH"]).write_text(text, encoding="utf-8")
PY
}

ensure_agent_bridges() {
  ln -sfn "study/AGENTS.md" "${REPO_ROOT}/AGENTS.override.md"
  ln -sfn "study/AGENTS.md" "${REPO_ROOT}/GEMINI.md"

  local exclude_file="${REPO_ROOT}/.git/info/exclude"
  if [[ -d "${REPO_ROOT}/.git/info" ]]; then
    touch "${exclude_file}"
    for entry in "/AGENTS.override.md" "/GEMINI.md"; do
      if ! grep -qxF "${entry}" "${exclude_file}"; then
        printf '%s\n' "${entry}" >> "${exclude_file}"
      fi
    done
  fi
}

cmd_apply() {
  render_to_local "${SCRIPT_DIR}/clice/clice.local.toml" "${REPO_ROOT}/.clice/clice.local.toml"
  for f in settings.json extensions.json launch.json tasks.json; do
    render_to_local "${SCRIPT_DIR}/vscode/${f}" "${REPO_ROOT}/.vscode/${f}"
  done
  ensure_agent_bridges
  echo "[OK] 已同步 .vscode/、.clice/clice.local.toml 并确认根目录 Agent 软链接。"
}

cmd_capture() {
  sanitize_to_template "${REPO_ROOT}/.clice/clice.local.toml" "${SCRIPT_DIR}/clice/clice.local.toml"
  for f in settings.json extensions.json launch.json tasks.json; do
    sanitize_to_template "${REPO_ROOT}/.vscode/${f}" "${SCRIPT_DIR}/vscode/${f}"
  done
  echo "[OK] 已将本地配置脱敏回收到 study/configs/，正在执行红线自检..."
  cmd_check
}

cmd_check() {
  STUDY_PATH="${STUDY_DIR}" python3 - <<'PY'
import os
from pathlib import Path
import re
import sys

study = Path(os.environ["STUDY_PATH"]).resolve()
errors: list[str] = []

def gh_slug(heading: str) -> str:
    h = heading.strip()
    h = re.sub(r"`([^`]*)`", r"\1", h)
    h = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", h)
    h = h.lower()
    cleaned = []
    for ch in h:
        if ch.isalnum() or ch in (" ", "-", "_"):
            cleaned.append(ch)
    return "".join(cleaned).strip().replace(" ", "-")

anchors_by_file: dict[Path, set[str]] = {}
md_files = sorted(study.rglob("*.md"))

for md in md_files:
    text = md.read_text(encoding="utf-8")
    slugs: set[str] = set()
    in_fence = False
    for line in text.splitlines():
        if line.lstrip().startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        m = re.match(r"^#{1,6}\s+(.+)$", line)
        if m:
            slugs.add(gh_slug(m.group(1)))
    anchors_by_file[md.resolve()] = slugs

forbidden_patterns = [
    (re.compile(r"/Users/(?!<username>)\S+"), "包含本机 /Users/ 绝对路径"),
    (re.compile(r"/Volumes/(?!\.\.\.)\S+"), "包含本机 /Volumes/ 挂载路径"),
    (re.compile(r"~/(?=\.config|\.local)"), "混用了 ~/ 路径（应统一写作 $HOME/）"),
]

for p in sorted(study.rglob("*")):
    if not p.is_file() or p.name == "sync-local.sh":
        continue
    text = p.read_text(encoding="utf-8")
    rel = p.relative_to(study)
    for regex, msg in forbidden_patterns:
        for m in regex.finditer(text):
            line_no = text[: m.start()].count("\n") + 1
            errors.append(f"[路径红线] study/{rel}:{line_no}: {msg} -> {m.group(0)}")

link_re = re.compile(r"\[[^\]]+\]\(([^)]+)\)")
for md in md_files:
    text = md.read_text(encoding="utf-8")
    rel = md.relative_to(study)
    in_fence = False
    for idx, line in enumerate(text.splitlines(), 1):
        if line.lstrip().startswith("```"):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        for m in link_re.finditer(line):
            raw_target = m.group(1).strip()
            if raw_target.startswith(("http://", "https://", "mailto:")):
                continue
            path_part, _, anchor = raw_target.partition("#")
            target_file = md.resolve() if not path_part else (md.parent / path_part).resolve()
            if not target_file.exists():
                errors.append(f"[断链] study/{rel}:{idx}: 目标不存在 -> {raw_target}")
                continue
            if anchor and target_file.suffix == ".md":
                known = anchors_by_file.get(target_file, set())
                if anchor.lower() not in known:
                    errors.append(
                        f"[无效锚点] study/{rel}:{idx}: #{anchor} 未在 {target_file.name} 中找到 (可用: {sorted(known)})"
                    )

if errors:
    for err in errors:
        print(err, file=sys.stderr)
    sys.exit(1)

print(f"[OK] 校验通过：{len(md_files)} 篇 Markdown 链接/锚点全部有效，且无本机隐私路径或 ~/ 混用。")
PY
}

case "${1:-}" in
  --apply)
    cmd_apply
    ;;
  --capture)
    cmd_capture
    ;;
  --check)
    cmd_check
    ;;
  *)
    usage
    exit 1
    ;;
esac
