#!/bin/sh
# pdfa-offline-kit 1.4.0 发布前包结构自检（纯 sh，无 Python）
# 断言：五包 SHA256 与 SHA256SUMS.txt 一致；每包含「用前必看.md」原名；条目名无 #U 转义串。
set -eu

PACKAGES="00-pdf-core 01-doc-convert 02-meta-optional 03-image-optional 04-utils-optional"
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"

fail=0
ok()   { printf '  OK   %s\n' "$*"; }
bad()  { printf '  FAIL %s\n' "$*" >&2; fail=1; }

# 以 UTF-8 locale 读取 zip 条目，避免 Info-ZIP unzip 在 C locale 下输出 #Uxxxx
_loc=""
if command -v locale >/dev/null 2>&1; then
  for c in C.UTF-8 C.utf8 en_US.UTF-8 UTF-8; do
    if locale -a 2>/dev/null | grep -qix "$c"; then _loc="$c"; break; fi
  done
fi
if [ -z "$_loc" ]; then
  echo "[x] 系统没有可用 UTF-8 locale，无法可靠校验中文条目名" >&2
  exit 1
fi
LC_ALL="$_loc"; export LC_ALL
echo "pdfa-offline-kit 发布包自检（locale=$LC_ALL）"

[ -f SHA256SUMS.txt ] || { echo "[x] 缺 SHA256SUMS.txt" >&2; exit 1; }

for p in $PACKAGES; do
  z="$p.zip"
  [ -f "$z" ] || { bad "$z 不存在"; continue; }
  if grep "  $z\$" SHA256SUMS.txt | sha256sum -c - >/dev/null 2>&1; then
    ok "$z SHA256"
  else
    bad "$z SHA256 与 SHA256SUMS.txt 不一致"
  fi
  list=$(unzip -Z -1 "$z")
  if printf '%s\n' "$list" | grep -qx "$p/用前必看.md"; then
    ok "$z 含 $p/用前必看.md 原名"
  else
    bad "$z 缺 $p/用前必看.md 原名"
  fi
  if printf '%s\n' "$list" | grep -q '#U[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]'; then
    bad "$z 条目名出现 #Uxxxx 转义串"
  else
    ok "$z 无 #Uxxxx 转义条目"
  fi
done

[ "$fail" = 0 ] || { echo "[x] 自检未通过" >&2; exit 1; }
echo "[✓] 五包全部通过"
