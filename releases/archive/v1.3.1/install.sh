#!/bin/sh
# ============================================================
#  pdfa-offline-kit 1.3.1 正式安装脚本（Linux x86_64，全离线 · 零 AI）
#
#  包序（与各包 用前必看.md 一致）:
#    00-runtime-core          必装核心 1/5  CPython 3.12 + Ghostscript
#    01-pdfa-engine           必装核心 2/5  veraPDF + JRE21 + qpdf + pdfa
#    02-doc-data              必装核心 3/5  Pandoc + lxml/共享小库
#    03-pdfjs-libs            必装核心 4/5  Node + pdf.js + canvas
#    04-build-libs            必装核心 5/5  cmake/meson/ninja + pikepdf 等
#    05-extractors-optional   可选 1/2     提取器 + 元数据（PyMuPDF 1.26.7/pdfminer/pdfplumber/PDFBox）
#    06-image-tools-optional  可选 2/2     图片处理（pyvips/ExifTool/MozJPEG/oxipng）+ Typst
#
#  用法:
#    ./install.sh [前缀] [--with-optional] [--crypto] [--skip-tests]
#    ./install.sh $HOME/.local --with-optional
#    sudo ./install.sh /opt --with-optional
#  环境变量:
#    BINDIR=<目录>        命令包装目录（默认: 前缀=/opt 时 /usr/local/bin，
#                         否则 <前缀>/bin）
#    PACKAGES_DIR=<目录>  七个 zip（或已解压的七个目录）所在目录；
#                         默认依次找 脚本目录、脚本目录/dist、当前目录、当前目录/dist
#  可选包按需: --with-optional 装在场的可选包（05/06 独立下载、独立安装，
#              缺哪个就只装另一个；都不在则只装核心并留指引入口）
#
#  强制包内 Python 3.12: 本套 wheel 均为 cp312/abi3，系统 Python
#  （含 3.11）装不上或导入失败。本脚本只用 00 包解出的解释器，
#  不接受系统 python / PYTHON 覆盖；版本不对直接报错退出（码 4）。
#  全程离线: pip 一律 --no-index，只从包内 wheels/ 取件。
# ============================================================
set -eu

VERSION="1.3.1"
CORE_PACKAGES="00-runtime-core 01-pdfa-engine 02-doc-data 03-pdfjs-libs 04-build-libs"
OPTIONAL_PACKAGES="05-extractors-optional 06-image-tools-optional"

PREFIX=""
WITH_OPTIONAL=0
WITH_CRYPTO=0
SKIP_TESTS=0
PACKAGES_DIR="${PACKAGES_DIR:-}"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }
die4() { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 4; }

usage() {
  sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

for arg in "$@"; do
  case "$arg" in
    --with-optional|--all) WITH_OPTIONAL=1 ;;
    --crypto) WITH_CRYPTO=1 ;;
    --skip-tests) SKIP_TESTS=1 ;;
    -h|--help) usage ;;
    --packages=*) PACKAGES_DIR="${arg#--packages=}" ;;
    --*) die "未知选项: $arg（--help 看用法）" ;;
    *) [ -z "$PREFIX" ] || die "多余参数: $arg"; PREFIX="$arg" ;;
  esac
done
PREFIX="${PREFIX:-${PDFA_PREFIX:-/opt}}"
if [ -z "${BINDIR:-}" ]; then
  if [ "$PREFIX" = "/opt" ]; then BINDIR="/usr/local/bin"; else BINDIR="$PREFIX/bin"; fi
fi
HERE=$(cd "$(dirname "$0")" && pwd)

[ "$(uname -s)" = "Linux" ]  || die "仅支持 Linux（当前 $(uname -s)）"
[ "$(uname -m)" = "x86_64" ] || die "仅支持 x86_64（当前 $(uname -m)）"
for tool in tar unzip; do
  command -v "$tool" >/dev/null 2>&1 || die "缺少 $tool，请先用系统包管理器装上再跑本脚本"
done

# ---- 定位六包：zip 或已解压目录均可 ----
find_packages() {
  for d in "$PACKAGES_DIR" "$HERE" "$HERE/dist" "$PWD" "$PWD/dist"; do
    [ -n "$d" ] || continue
    if [ -f "$d/00-runtime-core.zip" ] || [ -d "$d/00-runtime-core" ]; then
      (cd "$d" && pwd); return 0
    fi
  done
  return 1
}
PKG_DIR=$(find_packages) || die "找不到七包（00-runtime-core.zip 等）。把 zip 放到脚本同目录或 dist/ 下，或用 PACKAGES_DIR=<目录> 指定"
say "pdfa-offline-kit $VERSION：包目录 $PKG_DIR"
say "安装前缀 $PREFIX，命令目录 $BINDIR，可选包: $([ "$WITH_OPTIONAL" = 1 ] && echo 装 || echo 不装)"

SELECTED="$CORE_PACKAGES"
if [ "$WITH_OPTIONAL" = 1 ]; then
  for p in $OPTIONAL_PACKAGES; do
    if [ -f "$PKG_DIR/$p.zip" ] || [ -d "$PKG_DIR/$p" ]; then
      SELECTED="$SELECTED $p"
    else
      warn "$p 不在场，跳过（可选包按需下载；对应命令将留指引入口）"
    fi
  done
fi

# ---- 校验和（有 SHA256SUMS.txt 就核对选中包）----
if [ -f "$PKG_DIR/SHA256SUMS.txt" ] && command -v sha256sum >/dev/null 2>&1; then
  say "核对 SHA256SUMS.txt"
  for p in $SELECTED; do
    [ -f "$PKG_DIR/$p.zip" ] || continue
    (cd "$PKG_DIR" && grep "  $p.zip\$" SHA256SUMS.txt | sha256sum -c - >/dev/null) \
      || die "$p.zip 校验和对不上，包可能损坏或版本混杂，停下重下"
  done
elif [ -f "$HERE/SHA256SUMS.txt" ] && command -v sha256sum >/dev/null 2>&1; then
  say "核对 SHA256SUMS.txt"
  for p in $SELECTED; do
    [ -f "$PKG_DIR/$p.zip" ] || continue
    (cd "$PKG_DIR" && grep "  $p.zip\$" "$HERE/SHA256SUMS.txt" | sha256sum -c - >/dev/null) \
      || die "$p.zip 校验和对不上，包可能损坏或版本混杂，停下重下"
  done
fi

mkdir -p "$PREFIX" "$BINDIR" 2>/dev/null || die "写不了 $PREFIX 或 $BINDIR：换用户前缀（如 ./install.sh \$HOME/.local）或用 sudo"
[ -w "$PREFIX" ] && [ -w "$BINDIR" ] || die "写不了 $PREFIX 或 $BINDIR：换用户前缀（如 ./install.sh \$HOME/.local）或用 sudo"

# ---- 按序解包到暂存区（保留 用前必看/tests 供自检与查阅）----
STAGE="$PREFIX/.pdfa-offline-kit-$VERSION"
case "$STAGE" in */.pdfa-offline-kit-*) ;; *) die "暂存路径异常: $STAGE" ;; esac
rm -rf "$STAGE"; mkdir -p "$STAGE/packages"
for p in $SELECTED; do
  say "解包 $p"
  if [ -f "$PKG_DIR/$p.zip" ]; then
    unzip -q -o "$PKG_DIR/$p.zip" -d "$STAGE/packages"
  elif [ -d "$PKG_DIR/$p" ]; then
    cp -R --preserve=mode,timestamps "$PKG_DIR/$p" "$STAGE/packages/$p"
  else
    die "缺包: $p（必装核心 00–04 一个不能少；可选包 05/06 用 --with-optional 时也必须在场）"
  fi
  [ -f "$STAGE/packages/$p/用前必看.md" ] || warn "$p 缺 用前必看.md，包结构可能不对"
done
SRC="$STAGE/packages"

# 写命令包装：先删再写，避免穿透符号链接覆盖真实文件
write_wrapper() { # $1=命令名，其余为脚本正文（已展开）
  name="$1"; shift
  rm -f "$BINDIR/$name"
  { printf '#!/bin/sh\n'; printf '%s\n' "$@"; } > "$BINDIR/$name"
  chmod +x "$BINDIR/$name"
}

# ============================================================
# 00 · CPython 3.12（强制包内）+ Ghostscript + 7-Zip/jq
# ============================================================
say "[00] CPython 3.12.16 → $PREFIX/py312"
rm -rf "$PREFIX/py312"; mkdir -p "$PREFIX/py312"
tar -xzf "$SRC/00-runtime-core/runtime/"cpython-3.12.16*.tar.gz -C "$PREFIX/py312"
PY="$PREFIX/py312/python/bin/python3.12"
[ -x "$PY" ] || die4 "解压失败，找不到包内解释器 $PY"
PYVER=$("$PY" -c 'import sys; print("%d.%d" % sys.version_info[:2])')
[ "$PYVER" = "3.12" ] || die4 "包内解释器是 Python $PYVER，不是 3.12，已拒绝（不要改用系统 Python）"
say "包内 Python: $("$PY" -V 2>&1) ($PY)"
write_wrapper python3.12 "exec \"$PY\" \"\$@\""
write_wrapper pip3.12 "exec \"$PY\" -m pip \"\$@\""

say "[00] Ghostscript 10.08.1 / 7-Zip / jq"
mkdir -p "$PREFIX/doc-tools"
tar --no-same-owner -xzf "$SRC/00-runtime-core/tools/ghostscript/"ghostscript-*.tar.gz -C "$PREFIX/doc-tools"
GS_HOME=$(echo "$PREFIX"/doc-tools/ghostscript-*/)
GS_HOME="${GS_HOME%/}"
write_wrapper gs \
  "GS_HOME=\"$GS_HOME\"" \
  'LD_LIBRARY_PATH="$GS_HOME/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" GS_LIB="$GS_HOME/share/ghostscript/10.08.1/lib" exec "$GS_HOME/bin/gs" "$@"'
mkdir -p "$PREFIX/small-tools/7zip"
tar --no-same-owner -xJf "$SRC/00-runtime-core/tools/small/"7z*.tar.xz -C "$PREFIX/small-tools/7zip"
cp "$SRC/00-runtime-core/tools/small/jq-linux-amd64" "$PREFIX/small-tools/jq"
chmod +x "$PREFIX/small-tools/jq" "$PREFIX/small-tools/7zip/7zz"
write_wrapper 7zz "exec \"$PREFIX/small-tools/7zip/7zz\" \"\$@\""
write_wrapper 7z  "exec \"$PREFIX/small-tools/7zip/7zz\" \"\$@\""
write_wrapper jq  "exec \"$PREFIX/small-tools/jq\" \"\$@\""

# ============================================================
# 01 · veraPDF + JRE21 + qpdf + pdfa 命令
# ============================================================
say "[01] JRE 21 + veraPDF 1.30.4 + qpdf"
rm -rf "$PREFIX/jre21" "$PREFIX/verapdf" "$PREFIX/qpdf"
cp -R --preserve=mode,timestamps "$SRC/01-pdfa-engine/runtime/jre21" "$PREFIX/jre21"
cp -R --preserve=mode,timestamps "$SRC/01-pdfa-engine/engine/verapdf" "$PREFIX/verapdf"
mkdir -p "$PREFIX/qpdf"
unzip -q -o "$SRC/01-pdfa-engine/engine/qpdf/"qpdf-*.zip -d "$PREFIX/qpdf"
chmod +x "$PREFIX/verapdf/verapdf" "$PREFIX/qpdf/bin/qpdf" "$PREFIX/jre21/bin/"* 2>/dev/null || true
write_wrapper verapdf "export JAVA_HOME=\"$PREFIX/jre21\"" "exec \"$PREFIX/verapdf/verapdf\" \"\$@\""
write_wrapper qpdf "exec \"$PREFIX/qpdf/bin/qpdf\" \"\$@\""

# ICC：优先包内 Ghostscript 自带，其次系统；都没有则明示 convert 不可用
ICC=""
for c in "$GS_HOME/share/ghostscript/10.08.1/iccprofiles/srgb.icc" \
         /usr/share/color/icc/ghostscript/srgb.icc; do
  [ -f "$c" ] && { ICC="$c"; break; }
done
mkdir -p "$PREFIX/pdfa"
cp "$SRC/01-pdfa-engine/scripts/pdfa.py" "$PREFIX/pdfa/pdfa.py"
chmod +x "$PREFIX/pdfa/pdfa.py"
if [ -n "$ICC" ]; then
  sed "s|/ICCProfile (/usr/share/color/icc/ghostscript/srgb.icc)|/ICCProfile ($ICC)|" \
    "$SRC/01-pdfa-engine/scripts/PDFA_def.ps" > "$PREFIX/pdfa/PDFA_def.ps"
  say "pdfa convert 已绑定 ICC: $ICC"
else
  cp "$SRC/01-pdfa-engine/scripts/PDFA_def.ps" "$PREFIX/pdfa/PDFA_def.ps"
  warn "没找到 srgb.icc（包内 Ghostscript 未带、系统也没有）：pdfa check/info 可用，convert 将不可用"
fi
write_wrapper pdfa \
  "export VERAPDF_BIN=\"$BINDIR/verapdf\"" \
  "export GS_BIN=\"$BINDIR/gs\"" \
  "export PDFA_DEF=\"$PREFIX/pdfa/PDFA_def.ps\"" \
  "export ICC_PROFILE=\"$ICC\"" \
  "export PDFA_REQUIRE_BUNDLED=1" \
  "exec \"$PY\" \"$PREFIX/pdfa/pdfa.py\" \"\$@\""

# ============================================================
# 02 · Pandoc
# ============================================================
say "[02] Pandoc 3.15"
rm -rf "$PREFIX/doc-tools/pandoc"; mkdir -p "$PREFIX/doc-tools/pandoc"
tar --no-same-owner -xzf "$SRC/02-doc-data/tools/pandoc/"pandoc-*.tar.gz \
  -C "$PREFIX/doc-tools/pandoc" --strip-components=1
write_wrapper pandoc "exec \"$PREFIX/doc-tools/pandoc/bin/pandoc\" \"\$@\""

# ============================================================
# 03 · Node + pdf.js
# ============================================================
say "[03] Node + pdf.js"
DEST="$PREFIX/pdfjs-tools"
rm -rf "$DEST"; mkdir -p "$DEST/node" "$DEST/pdfjs"
tar --no-same-owner -xJf "$SRC/03-pdfjs-libs/tools/pdfjs/"node-*.tar.xz -C "$DEST/node" --strip-components=1
unzip -q -o "$SRC/03-pdfjs-libs/tools/pdfjs/"pdfjs-*-legacy-dist.zip -d "$DEST/pdfjs"
mkdir -p "$DEST/pdfjs/node_modules/@napi-rs/canvas" "$DEST/pdfjs/node_modules/@napi-rs/canvas-linux-x64-gnu"
tar --no-same-owner -xzf "$SRC/03-pdfjs-libs/tools/pdfjs/canvas-1.2.1.tgz" \
  -C "$DEST/pdfjs/node_modules/@napi-rs/canvas" --strip-components=1
tar --no-same-owner -xzf "$SRC/03-pdfjs-libs/tools/pdfjs/canvas-linux-x64-gnu-1.2.1.tgz" \
  -C "$DEST/pdfjs/node_modules/@napi-rs/canvas-linux-x64-gnu" --strip-components=1
cp "$SRC/03-pdfjs-libs/scripts/pdfjs-extract.mjs" "$SRC/03-pdfjs-libs/scripts/pdfjs-render.mjs" "$DEST/"
write_wrapper node "exec \"$DEST/node/bin/node\" \"\$@\""
write_wrapper pdfjs-text   "PDFJS_HOME=\"$DEST/pdfjs\" exec \"$DEST/node/bin/node\" \"$DEST/pdfjs-extract.mjs\" \"\$@\""
write_wrapper pdfjs-render "PDFJS_HOME=\"$DEST/pdfjs\" exec \"$DEST/node/bin/node\" \"$DEST/pdfjs-render.mjs\" \"\$@\""

# ============================================================
# 04 · 源码备查（MuPDF，默认不编译）
# ============================================================
mkdir -p "$PREFIX/source"
cp -R --preserve=mode,timestamps "$SRC/04-build-libs/source/mupdf" "$PREFIX/source/" 2>/dev/null || true

# ============================================================
# 05/06 · 可选：提取器/图片 wheel 在下面统一装；此处装二进制工具
# ============================================================
case " $SELECTED " in
  *" 05-extractors-optional "*) HAVE_05=1 ;;
  *) HAVE_05=0 ;;
esac
case " $SELECTED " in
  *" 06-image-tools-optional "*) HAVE_06=1 ;;
  *) HAVE_06=0 ;;
esac

if [ "$HAVE_06" = 1 ]; then
  say "[06] Typst 全套 / ExifTool / MozJPEG / oxipng（可选包）"
  O="$SRC/06-image-tools-optional"
  rm -rf "$PREFIX/doc-tools/typst"; mkdir -p "$PREFIX/doc-tools/typst"
  tar --no-same-owner -xJf "$O/tools/typst/"typst-*.tar.xz -C "$PREFIX/doc-tools/typst" --strip-components=1
  write_wrapper typst "exec \"$PREFIX/doc-tools/typst/typst\" \"\$@\""
  rm -rf "$PREFIX/exiftool"; mkdir -p "$PREFIX/exiftool"
  tar --no-same-owner -xzf "$O/tools/image/exiftool/"Image-ExifTool-*.tar.gz -C "$PREFIX/exiftool" --strip-components=1
  write_wrapper exiftool "exec perl \"$PREFIX/exiftool/exiftool\" \"\$@\""
  command -v perl >/dev/null 2>&1 || warn "系统没有 perl，exiftool 命令将跑不起来"
  tar --no-same-owner -xzf "$O/tools/image/mozjpeg/mozjpeg-4.1.1-linux-x86_64.tar.gz" -C "$PREFIX"
  for c in cjpeg djpeg jpegtran; do
    write_wrapper "$c" "exec \"$PREFIX/mozbin/$c\" \"\$@\""
  done
  rm -rf "$PREFIX/small-tools/oxipng"; mkdir -p "$PREFIX/small-tools/oxipng"
  tar --no-same-owner -xzf "$O/tools/image/"oxipng-*.tar.gz -C "$PREFIX/small-tools/oxipng" --strip-components=1
  write_wrapper oxipng "exec \"$PREFIX/small-tools/oxipng/oxipng\" \"\$@\""
  mkdir -p "$PREFIX/image-src"
  cp "$O"/source/image/*.tar.* "$PREFIX/image-src/" 2>/dev/null || true
else
  # 没装 06 也留入口：明确报错指引，不让用户/AI 回退系统工具将就
  for cmd in typst exiftool cjpeg djpeg jpegtran oxipng; do
    write_wrapper "$cmd" \
      "echo \"错误: $cmd 在 06-image-tools-optional 可选包里，本次未装。重跑 install.sh --with-optional；不要改用系统工具替代，结果会与本套对不上。\" >&2" \
      "exit 4"
  done
fi

if [ "$HAVE_05" = 1 ]; then
  # 提取器/元数据统一入口（治倔强：只走包内，不优先系统工具）
  say "[05] pdfa-extract / pdfa-meta / pdfbox-meta 统一入口"
  O="$SRC/05-extractors-optional"
  cp "$O/scripts/extract.py" "$PREFIX/pdfa/extract.py"
  cp "$O/scripts/metadata.py" "$PREFIX/pdfa/metadata.py"
  rm -rf "$PREFIX/pdfbox"; mkdir -p "$PREFIX/pdfbox"
  cp -R --preserve=mode,timestamps "$O/tools/pdfbox/." "$PREFIX/pdfbox/"
  write_wrapper pdfa-extract "export PDFA_REQUIRE_BUNDLED=1" "exec \"$PY\" \"$PREFIX/pdfa/extract.py\" \"\$@\""
  write_wrapper pdfa-meta "export PDFA_REQUIRE_BUNDLED=1" "exec \"$PY\" \"$PREFIX/pdfa/metadata.py\" \"\$@\""
  write_wrapper pdfbox-meta "exec \"$PREFIX/jre21/bin/java\" -cp \"$PREFIX/pdfbox:$PREFIX/pdfbox/*\" MetadataTool \"\$@\""
else
  # 没装 05 也留入口：明确报错指引，不让用户/AI 回退系统工具将就
  for cmd in pdfa-extract pdfa-meta pdfbox-meta; do
    write_wrapper "$cmd" \
      "echo \"错误: $cmd 在 05-extractors-optional 可选包里，本次未装。重跑 install.sh --with-optional；不要改用系统工具替代，结果会与本套对不上。\" >&2" \
      "exit 4"
  done
fi

# ============================================================
# Python wheel：按包序收集、一次离线事务装入包内 3.12
# （共享依赖跨包分布，如 lxml 在 02、cryptography 在 04，
#   逐包单独 pip 会因依赖未到齐失败，故收集齐再装；
#   optional-crypto 默认不装，--crypto 才装）
# ============================================================
say "先装基础 wheel（pip/setuptools/wheel，pyvips sdist 离线构建要用）"
"$PY" -m pip install -q --no-index --no-warn-script-location \
  --find-links="$SRC/00-runtime-core/wheels/base" \
  pip setuptools wheel packaging pyparsing typing_extensions \
  || die "基础 wheel 安装失败"
say "离线安装 Python wheel（包内 3.12，--no-index）"
FIND_LINKS=""
WHEEL_LIST="$STAGE/wheels.txt"; : > "$WHEEL_LIST"
for p in $SELECTED; do
  for d in $(find "$SRC/$p/wheels" -type d 2>/dev/null | sort); do
    case "$d" in
      */optional-crypto) [ "$WITH_CRYPTO" = 1 ] || continue ;;
    esac
    FIND_LINKS="$FIND_LINKS --find-links=$d"
  done
  find "$SRC/$p/wheels" -type f \( -name '*.whl' -o -name '*.tar.gz' \) 2>/dev/null | sort >> "$WHEEL_LIST"
done
if [ "$WITH_CRYPTO" != 1 ]; then
  grep -v '/optional-crypto/' "$WHEEL_LIST" > "$WHEEL_LIST.tmp" && mv "$WHEEL_LIST.tmp" "$WHEEL_LIST"
fi
[ -s "$WHEEL_LIST" ] || die "没收集到任何 wheel，包结构不对"
say "共 $(wc -l < "$WHEEL_LIST" | tr -d ' ') 个 wheel/sdist"
# shellcheck disable=SC2086
"$PY" -m pip install -q --no-index --no-build-isolation --no-warn-script-location \
  $FIND_LINKS -r "$WHEEL_LIST" \
  || die "wheel 离线安装失败（看上方 pip 输出；常见原因: glibc 太旧，cryptography 需 glibc ≥ 2.34）"
"$PY" -m pip check || die "pip check 未通过，依赖不闭合"

# ============================================================
# 自检：各包轻量 test（--strict）+ 关键命令冒烟
# ============================================================
if [ "$SKIP_TESTS" = 1 ]; then
  warn "已跳过自检（--skip-tests）"
else
  say "自检（各包 tests/test_light.py --strict，包内 3.12）"
  for p in $SELECTED; do
    PDFA_PREFIX="$PREFIX" PDFA_PYTHON="$PY" "$PY" "$SRC/$p/tests/test_light.py" --strict \
      || die "$p 自检未通过"
  done
  # 零 AI 闸门：本套不含模型权重与推理运行时，混进旧包就停
  for m in onnxruntime docling pymupdf4llm pymupdf_layout torch; do
    if "$PY" -c "import $m" 2>/dev/null; then
      die "检测到 $m：本套应为零 AI（无模型/无推理运行时），包可能混入旧版，停下重下"
    fi
  done
  echo "零 AI 闸门 OK（onnxruntime/docling/pymupdf4llm/pymupdf_layout/torch 均不存在）"
  say "命令冒烟"
  "$BINDIR/python3.12" -V
  "$BINDIR/gs" --version >/dev/null && echo "gs OK"
  "$BINDIR/verapdf" --version 2>&1 | grep -qi verapdf || die "veraPDF 冒烟失败"
  echo "verapdf OK"
  "$BINDIR/qpdf" --version | head -1
  "$BINDIR/pandoc" --version | head -1
  "$BINDIR/node" --version
  "$BINDIR/pdfa" --help >/dev/null 2>&1 || "$BINDIR/pdfa" 2>&1 | head -3 || true
  if [ "$HAVE_06" = 1 ]; then
    "$BINDIR/typst" --version
    "$BINDIR/oxipng" --version | head -1
  fi
  if [ "$HAVE_05" = 1 ]; then
    "$BINDIR/pdfa-extract" --help >/dev/null && echo "pdfa-extract OK"
    "$BINDIR/pdfa-meta" --help >/dev/null && echo "pdfa-meta OK"
    "$BINDIR/pdfbox-meta" 2>&1 | grep -q "pdfbox-meta show" && echo "pdfbox-meta OK" || die "pdfbox-meta 冒烟失败"
  fi
fi

echo
say "pdfa-offline-kit $VERSION 安装完成"
echo "  前缀: $PREFIX    命令目录: $BINDIR"
echo "  核心命令: pdfa check|info|convert / verapdf / qpdf / gs / pandoc / node / pdfjs-text"
[ "$HAVE_05" = 1 ] && echo "  可选命令(05): pdfa-extract（统一提取器）/ pdfa-meta / pdfbox-meta（元数据）"
[ "$HAVE_06" = 1 ] && echo "  可选命令(06): typst / exiftool / cjpeg / oxipng（图片处理与排版）"
[ "$WITH_OPTIONAL" != 1 ] && echo "  05/06 可选包未装：需要提取器/图片/Typst 时重跑并加 --with-optional"
case ":$PATH:" in
  *":$BINDIR:"*) ;;
  *) echo "  注意: $BINDIR 不在 PATH 里，先 export PATH=\"$BINDIR:\$PATH\"" ;;
esac
echo "  Python 一律用 $BINDIR/python3.12（包内 3.12），不要用系统 Python"
