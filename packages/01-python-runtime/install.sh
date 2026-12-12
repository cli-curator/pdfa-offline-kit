#!/bin/sh
# ============================================================
#  01 · Python 运行时安装（Linux x86_64）
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local
#  装完得到: <前缀>/py312  +  python3.12 / pip3.12 命令
# ============================================================
set -eu
PREFIX="${1:-/opt}"
BINDIR="${BINDIR:-/usr/local/bin}"
HERE=$(cd "$(dirname "$0")" && pwd)

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Linux" ]  || die "仅支持 Linux"
[ "$(uname -m)" = "x86_64" ] || die "仅支持 x86_64（当前 $(uname -m)）"

mkdir -p "$PREFIX" "$BINDIR"

say "解压 CPython 3.12 → $PREFIX/py312"
rm -rf "$PREFIX/py312"; mkdir -p "$PREFIX/py312"
tar -xzf "$HERE/runtimes/cpython-3.12.16 20261210-x86_64-unknown-linux-gnu-install_only.tar.gz" -C "$PREFIX/py312"
PY="$PREFIX/py312/python/bin/python3.12"
[ -x "$PY" ] || die "解压失败，找不到 $PY"
"$PY" -V

say "安装基础打包工具（离线）"
"$PY" -m pip install -q --no-index --find-links="$HERE/wheels" \
      pip setuptools wheel packaging pyparsing typing_extensions --no-warn-script-location

say "写入命令到 $BINDIR"
# 先删再写：若目标是符号链接，直接用 > 会穿透链接覆盖链接指向的真实文件
rm -f "$BINDIR/python3.12" "$BINDIR/pip3.12"
printf '#!/bin/sh\nexec "%s" "$@"\n' "$PY" > "$BINDIR/python3.12"
printf '#!/bin/sh\nexec "%s" -m pip "$@"\n' "$PY" > "$BINDIR/pip3.12"
chmod +x "$BINDIR/python3.12" "$BINDIR/pip3.12"

say "自检"
"$BINDIR/python3.12" "$HERE/test_python_runtime.py" || die "自检未通过"

echo
say "01 安装完成：$("$PY" -V)"
echo "  下一步: 安装 02-pdf-libs"
