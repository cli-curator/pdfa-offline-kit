#!/bin/sh
# ============================================================
#  02 · PDF Python 库安装（Linux x86_64）
#  前置: 先装 01-python-runtime
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local
# ============================================================
set -eu
PREFIX="${1:-/opt}"
BINDIR="${BINDIR:-/usr/local/bin}"
HERE=$(cd "$(dirname "$0")" && pwd)

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Linux" ]  || die "仅支持 Linux"
[ "$(uname -m)" = "x86_64" ] || die "仅支持 x86_64"

# ---- 找 01 装的 Python ----
PY=""
for c in "$PREFIX/py312/python/bin/python3.12" "$BINDIR/python3.12" "$(command -v python3.12 2>/dev/null || true)"; do
  [ -n "$c" ] && [ -x "$c" ] && { PY="$c"; break; }
done
[ -n "$PY" ] || die "找不到 Python 3.12，请先安装 01-python-runtime"
"$PY" -c "import sys; assert sys.version_info[:2]==(3,12)" 2>/dev/null || die "$PY 不是 3.12"
say "使用 Python: $PY ($("$PY" -V 2>&1))"

say "安装 PDF 库（26 个 wheel，全离线）"
"$PY" -m pip install -q --no-index --find-links="$HERE/wheels" \
      -r "$HERE/requirements.txt" --no-warn-script-location

say "自检"
"$PY" "$HERE/test_pdf_libs.py" || die "自检未通过"

echo
say "02 安装完成"
echo "  下一步: 安装 03-pdfa-engine"
