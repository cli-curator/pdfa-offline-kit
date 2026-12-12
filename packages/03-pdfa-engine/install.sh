#!/bin/sh
# ============================================================
#  03 · PDF/A 引擎安装（Linux x86_64）
#  前置: 先装 01-python-runtime（pdfa 命令要用 Python）
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local
# ============================================================
set -eu
PREFIX="${1:-/opt}"
BINDIR="${BINDIR:-/usr/local/bin}"
HERE=$(cd "$(dirname "$0")" && pwd)

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Linux" ]  || die "仅支持 Linux"
[ "$(uname -m)" = "x86_64" ] || die "仅支持 x86_64"
command -v unzip >/dev/null || die "缺少 unzip"

mkdir -p "$PREFIX" "$BINDIR"

# ---- Java 运行时（jlink 裁剪版，60MB，够 veraPDF 用）----
say "JRE 21 → $PREFIX/jre21"
rm -rf "$PREFIX/jre21"; cp -a "$HERE/runtimes/jre-21-vera" "$PREFIX/jre21"
JAVA="$PREFIX/jre21/bin/java"
"$JAVA" -version 2>&1 | head -1

# ---- veraPDF（已装目录，免交互安装器）----
say "veraPDF 1.30.4 → $PREFIX/verapdf"
rm -rf "$PREFIX/verapdf"; cp -a "$HERE/runtimes/verapdf-1.30.4-linux" "$PREFIX/verapdf"
chmod +x "$PREFIX/verapdf/verapdf" 2>/dev/null || true
JAVA_HOME="$PREFIX/jre21" "$PREFIX/verapdf/verapdf" --version 2>&1 | grep -i "veraPDF" || die "veraPDF 无法运行"

# ---- qpdf ----
say "qpdf → $PREFIX/qpdf"
rm -rf "$PREFIX/qpdf"; mkdir -p "$PREFIX/qpdf"
unzip -q -o "$HERE/runtimes/qpdf-12.4.3-bin-linux-x86_64.zip" -d "$PREFIX/qpdf"
"$PREFIX/qpdf/bin/qpdf" --version | head -1

# ---- PDF/A 定义文件 + ICC ----
ICC="/usr/share/color/icc/ghostscript/srgb.icc"
mkdir -p "$PREFIX/pdfa"
cp "$HERE/scripts/pdfa.py" "$PREFIX/pdfa/pdfa.py"; chmod +x "$PREFIX/pdfa/pdfa.py"
if [ -f "$ICC" ]; then
  sed "s|/ICCProfile (srgb.icc)|/ICCProfile ($ICC)|" "$HERE/scripts/PDFA_def.ps" > "$PREFIX/pdfa/PDFA_def.ps"
  say "已绑定 ICC: $ICC"
else
  cp "$HERE/scripts/PDFA_def.ps" "$PREFIX/pdfa/PDFA_def.ps"
  warn "未找到 Ghostscript ICC，PDF/A 转换将不可用"
  warn "装 Ghostscript: apt install -y ghostscript"
fi

# ---- 命令包装 ----
say "写入命令到 $BINDIR"
# 先删再写：若目标是符号链接，直接用 > 会穿透链接覆盖链接指向的真实文件
rm -f "$BINDIR/verapdf" "$BINDIR/qpdf"
printf '#!/bin/sh\nexport JAVA_HOME="%s"\nexec "%s/verapdf" "$@"\n' \
  "$PREFIX/jre21" "$PREFIX/verapdf" > "$BINDIR/verapdf"
printf '#!/bin/sh\nexec "%s/qpdf/bin/qpdf" "$@"\n' "$PREFIX" > "$BINDIR/qpdf"
chmod +x "$BINDIR/verapdf" "$BINDIR/qpdf"

# pdfa 命令需要 01 的 Python
PY=""
for c in "$PREFIX/py312/python/bin/python3.12" "$BINDIR/python3.12" "$(command -v python3.12 2>/dev/null || true)"; do
  [ -n "$c" ] && [ -x "$c" ] && { PY="$c"; break; }
done
if [ -n "$PY" ]; then
  rm -f "$BINDIR/pdfa"
  printf '#!/bin/sh\nexport VERAPDF_BIN="%s/verapdf"\nexport GS_BIN="/usr/bin/gs"\nexport PDFA_DEF="%s/pdfa/PDFA_def.ps"\nexport ICC_PROFILE="%s"\nexec "%s" "%s/pdfa/pdfa.py" "$@"\n' \
    "$BINDIR" "$PREFIX" "$ICC" "$PY" "$PREFIX" > "$BINDIR/pdfa"
  chmod +x "$BINDIR/pdfa"
  say "pdfa 命令已绑定 Python: $PY"
else
  warn "找不到 Python 3.12，跳过 pdfa 命令（装完 01 后重跑本脚本即可）"
fi

# ---- 自检 ----
say "自检"
if [ -n "$PY" ]; then
  PATH="$BINDIR:$PATH" JAVA_HOME="$PREFIX/jre21" PDFA_DEF="$PREFIX/pdfa/PDFA_def.ps" \
    "$PY" "$HERE/test_pdfa_engine.py" || die "自检未通过"
else
  JAVA_HOME="$PREFIX/jre21" "$BINDIR/verapdf" --version 2>&1 | grep -i verapdf
  warn "未跑完整自检（缺 Python），仅验证了 veraPDF"
fi

echo
say "03 安装完成"
echo "  试一下: pdfa check 你的文件.pdf"
