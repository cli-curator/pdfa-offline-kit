#!/bin/sh
# ============================================================
#  04 · 可选加密与压缩库安装（Linux x86_64）
#  前置: 先装 01-python-runtime
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local
#
#  仅当你需要对文件做加密、签名或国密算法（SM2/SM3/SM4）处理时才需要安装；
#  只做 PDF/A 检查与转换的用户可以跳过本包。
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
# 只用 01 的运行时；不接受系统 python3.12，否则 wheel 会装进系统环境。
PY=""
for c in "${PYTHON:-}" "$PREFIX/py312/python/bin/python3.12" "$BINDIR/python3.12"; do
  [ -n "$c" ] && [ -x "$c" ] && { PY="$c"; break; }
done
[ -n "$PY" ] || die "找不到 01 装的 Python 3.12（\$PREFIX/py312 或 \$BINDIR/python3.12）。请先装 01-python-runtime；确实要指定解释器时用 PYTHON=/path/to/python3.12"
"$PY" -c "import sys; assert sys.version_info[:2]==(3,12)" 2>/dev/null || die "$PY 不是 3.12"
say "使用 Python: $PY ($("$PY" -V 2>&1))"

say "安装加密与压缩库（$(ls "$HERE/wheels"/*.whl | wc -l | tr -d ' ') 个 wheel，全离线）"
"$PY" -m pip install -q --no-index --find-links="$HERE/wheels" \
      -r "$HERE/requirements.txt" --no-warn-script-location

say "自检"
"$PY" "$HERE/test_optional_crypto.py" || die "自检未通过"

echo
say "04 安装完成（可选包）"
echo "  不需要时可随时卸载："
echo "    $PY -m pip uninstall -y pynacl zstandard gmssl pycryptodomex"
