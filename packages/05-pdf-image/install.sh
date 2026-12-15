#!/bin/sh
# ============================================================
#  05 · PDF 图片处理工具链安装（Linux x86_64）
#  前置: 先装 01-python-runtime
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local
#
#  给"要把 PDF 里的图片抽出来重压 / 读 EXIF / 转色彩空间"的场景用：
#  pyvips + 预编译 libvips（含 MozJPEG）、ExifTool、以及可自行编译的源码包。
#  只做 PDF/A 检查与转换的用户不需要装本包。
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
for c in "${PYTHON:-}" "$PREFIX/py312/python/bin/python3.12" "$BINDIR/python3.12"; do
  [ -n "$c" ] && [ -x "$c" ] && { PY="$c"; break; }
done
[ -n "$PY" ] || die "找不到 01 装的 Python 3.12（\$PREFIX/py312 或 \$BINDIR/python3.12）。请先装 01-python-runtime；确实要指定解释器时用 PYTHON=/path/to/python3.12"
"$PY" -c "import sys; assert sys.version_info[:2]==(3,12)" 2>/dev/null || die "$PY 不是 3.12"
say "使用 Python: $PY ($("$PY" -V 2>&1))"

say "安装图片库（$(ls "$HERE/wheels"/*.whl "$HERE/wheels"/*.tar.gz 2>/dev/null | wc -l | tr -d ' ') 个离线包）"
# pyvips 上游只有 sdist，离线构建要先有 setuptools / wheel（01 的运行时未必预装）
"$PY" -c "import setuptools, wheel" 2>/dev/null || \
  "$PY" -m pip install -q --no-index --find-links="$HERE/wheels" setuptools wheel --no-warn-script-location
"$PY" -m pip install -q --no-index --no-build-isolation --find-links="$HERE/wheels" \
      -r "$HERE/requirements.txt" --no-warn-script-location

# ---- ExifTool：纯 Perl 脚本，解包即用，不做编译 ----
say "展开 ExifTool"
mkdir -p "$PREFIX/exiftool"
tar -xzf "$HERE/tools/Image-ExifTool-13.68.tar.gz" -C "$PREFIX/exiftool" --strip-components=1
mkdir -p "$BINDIR"
cat > "$BINDIR/exiftool" <<EOF
#!/bin/sh
exec perl "$PREFIX/exiftool/exiftool" "\$@"
EOF
chmod +x "$BINDIR/exiftool"

# ---- 源码包留在前缀下，需要自己编译 MozJPEG/libvips 时用 ----
say "放置源码包（$PREFIX/image-src）"
mkdir -p "$PREFIX/image-src"
cp "$HERE"/src/*.tar.* "$PREFIX/image-src/"

say "自检"
EXIFTOOL="$BINDIR/exiftool" "$PY" "$HERE/test_pdf_image.py" || die "自检未通过"

echo
say "05 安装完成（可选包）"
echo "  命令： exiftool -ver        python3.12 -c 'import pyvips; print(pyvips.version(0),pyvips.version(1),pyvips.version(2))'"
echo "  源码： $PREFIX/image-src/    （编译 libvips/MozJPEG 见本包 README）"
echo "  卸载： $PY -m pip uninstall -y pyvips pyvips-binary cffi pycparser meson ninja cmake"
