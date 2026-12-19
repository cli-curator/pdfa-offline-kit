#!/usr/bin/env bash
# 发版后自检：确认 latest release 自带全部四个包（含可选 04），且哈希与 SHA256SUMS.txt 一致。
#
#   bash scripts/check-release.sh            # 检查最新发行版
#   bash scripts/check-release.sh v1.0.4     # 检查指定 tag
#
# 退出码：0 全过；1 有硬错误（缺包 / 哈希不符 / 链接不可下载）。
# 依赖：curl、python3（仅标准库）。

set -uo pipefail

REPO="${REPO:-cli-curator/pdfa-offline-kit}"
TAG="${1:-}"
API="https://api.github.com/repos/${REPO}"
RAW="https://raw.githubusercontent.com/${REPO}/main"
PKGS=(01-python-runtime.zip 02-pdf-libs.zip 03-pdfa-engine.zip 04-optional-crypto.zip 05-pdf-image.zip 06-doc-tools.zip)

fail=0
warn=0
err()  { printf '  \033[31m✗\033[0m %s\n' "$*"; fail=1; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
note() { printf '  \033[33m!\033[0m %s\n' "$*"; warn=1; }

# 优先用本地 git 里的 origin/main：raw.githubusercontent 与 contents API 都有 CDN 缓存，
# 刚推送会读到旧内容，导致误报“文档已过期”。
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -d "$ROOT/.git" ]; then git -C "$ROOT" fetch -q origin main 2>/dev/null || true; fi

fetch_repo_file() {
  if [ -d "$ROOT/.git" ] && git -C "$ROOT" cat-file -e "origin/main:$1" 2>/dev/null; then
    git -C "$ROOT" show "origin/main:$1"; return 0
  fi
  curl -fsSL -H "Accept: application/vnd.github.raw" "${API}/contents/$1?ref=main" 2>/dev/null \
    || curl -fsSL "${RAW}/$1" 2>/dev/null
}

# API 优先走 gh（已认证，限额 5000/h）；未登录时才用 curl（60/h，很快会 403）。
api_get() {
  if command -v gh >/dev/null 2>&1 && gh api "$1" 2>/dev/null; then return 0; fi
  curl -fsSL "https://api.github.com/$1" 2>/dev/null
}

command -v curl >/dev/null || { echo "需要 curl"; exit 1; }
command -v python3 >/dev/null || { echo "需要 python3"; exit 1; }

if [ -n "$TAG" ]; then
  REL_URL="${API}/releases/tags/${TAG}"
else
  REL_URL="${API}/releases/latest"
fi

echo "== 发行版 =="
rel_path="${REL_URL#https://api.github.com/}"
if ! rel="$(api_get "$rel_path")"; then
  echo "无法获取发行版信息：$REL_URL"
  echo "（未认证的 API 限额 60 次/小时；用 gh auth login 或 gh api 可提到 5000）"
  exit 1
fi

tag_name="$(printf '%s' "$rel" | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"])')"
is_latest="$(printf '%s' "$rel" | python3 -c 'import json,sys;print(json.load(sys.stdin).get("draft",False))')"
echo "  tag: ${tag_name}"

# 名称 -> 服务端 sha256
printf '%s' "$rel" | python3 -c '
import json,sys
d=json.load(sys.stdin)
for a in d.get("assets",[]):
    print(a["name"]+"\t"+(a.get("digest") or "-")+"\t"+str(a["size"]))
' > /tmp/_rel_assets.tsv

echo "== 资产齐备 =="
for p in "${PKGS[@]}"; do
  line="$(awk -F'\t' -v n="$p" '$1==n' /tmp/_rel_assets.tsv)"
  if [ -z "$line" ]; then
    err "缺少 ${p}（最新发行版必须自带全部四个包，否则 releases/latest/download 会 404）"
  else
    sz="$(printf '%s' "$line" | cut -f3)"
    ok "${p} 存在（$((sz/1048576)) MB）"
  fi
done

echo "== 哈希一致 =="
sums="$(fetch_repo_file SHA256SUMS.txt)"
if [ -z "$sums" ]; then
  err "取不到 SHA256SUMS.txt"
else
  for p in "${PKGS[@]}"; do
    want="$(printf '%s\n' "$sums" | awk -v n="$p" '$2==n{print $1}')"
    have="$(awk -F'\t' -v n="$p" '$1==n{split($2,a,":");print a[2]}' /tmp/_rel_assets.tsv)"
    if [ -z "$want" ]; then
      note "${p} 不在 SHA256SUMS.txt 里"
    elif [ -z "$have" ] || [ "$have" = "-" ]; then
      note "${p} 服务端无 digest，跳过比对"
    elif [ "$want" = "$have" ]; then
      ok "${p} ${want:0:12}…"
    else
      err "${p} 哈希不符：资产 ${have:0:12}… ≠ SHA256SUMS ${want:0:12}…"
    fi
  done
fi

echo "== latest 下载链接 =="
if [ "$tag_name" != "$(api_get "repos/${REPO}/releases/latest" | python3 -c 'import json,sys;print(json.load(sys.stdin)["tag_name"])')" ]; then
  note "检查的不是最新发行版（${tag_name}），跳过链接检查"
else
  for p in "${PKGS[@]}"; do
    code="$(curl -sIL -o /dev/null -w '%{http_code}' --max-time 30 \
      "https://github.com/${REPO}/releases/latest/download/${p}")"
    if [ "$code" = "200" ]; then
      ok "latest/download/${p} → 200"
    else
      err "latest/download/${p} → ${code}"
    fi
  done
fi

echo "== manifest 一致性 =="
man="$(fetch_repo_file manifest.json)"
if [ -z "$man" ]; then
  note "取不到 manifest.json"
else
  mver="$(printf '%s' "$man" | python3 -c 'import json,sys;print(json.load(sys.stdin).get("version",""))')"
  if [ "v${mver}" = "$tag_name" ]; then ok "manifest.version = ${mver}"; else err "manifest.version=${mver} 与 ${tag_name} 不符"; fi
  printf '%s' "$man" | python3 -c '
import json,sys
d=json.load(sys.stdin)
for p in d.get("packages",[]): print("PKG\t"+p["file"]+"\t"+p["sha256"])
s=d.get("standalone")
if s: print("SA\t"+s["file"]+"\t"+s["sha256"]+"\t"+str(s.get("bytes","")))
o=d.get("optional")
if o: print("OPT\t"+o["file"]+"\t"+o["sha256"]+"\t"+str(o.get("bytes","")))
' > /tmp/_man.tsv
  while IFS=$'\t' read -r kind file hash rest; do
    case "$kind" in
      PKG)
        want="$(printf '%s\n' "$sums" | awk -v n="$file" '$2==n{print $1}')"
        if [ -n "$want" ] && [ "$want" = "$hash" ]; then ok "manifest ${file} 哈希正确"
        else err "manifest ${file} 哈希与 SHA256SUMS 不符"; fi ;;
      SA|OPT)
        have="$(awk -F'\t' -v n="$file" '$1==n{split($2,a,":");print a[2]}' /tmp/_rel_assets.tsv)"
        if [ -z "$have" ]; then err "manifest 声明了 ${file}，但发行版里没有"
        elif [ "$have" = "$hash" ]; then ok "manifest ${file} 哈希正确"
        else err "manifest ${file} 哈希与资产不符"; fi ;;
    esac
  done < /tmp/_man.tsv
fi

echo "== README 哈希前缀 =="
for lang in README.md README.en.md; do
  body="$(fetch_repo_file "${lang}")"
  [ -z "$body" ] && { note "${lang} 取不到"; continue; }
  for p in "${PKGS[@]}"; do
    want="$(printf '%s\n' "$sums" | awk -v n="$p" '$2==n{print $1}')"
    [ -z "$want" ] && continue
    pre="${want:0:8}"
    # 不用 printf|grep -q：pipefail 下 grep 提前退出会让 printf 收到 SIGPIPE，
    # 管道返回 141，从而随机误报“文档已过期”。
    if [[ "$body" == *"$pre"* ]]; then
      ok "${lang} 含 ${p} 前缀 ${pre}"
    else
      err "${lang} 未出现 ${p} 的哈希前缀 ${pre}（文档已过期）"
    fi
  done
done

echo
if [ "$fail" -ne 0 ]; then
  echo "结论：有硬错误，按上面 ✗ 逐条处理："
  echo "  · 资产缺失/哈希不符 → gh release upload ${tag_name} dist/01-python-runtime.zip dist/02-pdf-libs.zip dist/03-pdfa-engine.zip dist/04-optional-crypto.zip dist/05-pdf-image.zip dist/06-doc-tools.zip --repo ${REPO}"
  echo "  · 文档过期 → 改 README / manifest.json 后 git push"
  exit 1
fi
[ "$warn" -ne 0 ] && echo "结论：通过，但有告警。" || echo "结论：全部通过。"
exit 0
