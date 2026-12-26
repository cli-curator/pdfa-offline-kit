#!/bin/sh
# ============================================================
#  pdfa-offline-kit 1.4.0 安装脚本（Linux x86_64，全离线 · 零 AI · 无 Python 运行时）
#
#  按功能重切后的包序（2 必装 + 3 可选）:
#    00-pdf-core          必装 1/2  PDF 全链路核心：Ghostscript + srgb.icc + PDFA_def.ps
#                                   + veraPDF 1.30.4 + JRE21 + qpdf 12.4.3
#                                   + pdfatool（纯 Go）+ pdfx（Zig/pdfium）+ kit
#    01-doc-convert       必装 2/2  文档转换与排版：Pandoc 3.15 + Typst
#    02-meta-optional     可选 1/3  元数据：ExifTool 13.68 + PDFBox 3.0.8 + bundled perl
#    03-image-optional    可选 2/3  图像优化：MozJPEG + oxipng
#    04-utils-optional    可选 3/3  通用辅助与构建：7-Zip + jq + cmake 4.5.1 + ninja 1.13.2
#
#  用法:
#    ./install.sh [前缀] [--with-optional] [--skip-tests]
#    ./install.sh $HOME/.local --with-optional
#    sudo ./install.sh /opt --with-optional
#  环境变量:
#    BINDIR=<目录>        命令包装目录（默认: 前缀=/opt 时 /usr/local/bin，否则 <前缀>/bin）
#    PACKAGES_DIR=<目录>  五个 zip（或已解压目录）所在目录；
#                         默认依次找 脚本目录、脚本目录/dist、当前目录、当前目录/dist
#
#  1.4.0 架构: Zig 负责 pdfium C ABI 文本提取/行合并/几何 markdown（pdfx，79 KB）；
#  纯 Go（CGO_ENABLED=0）负责 CLI/元数据/qpdf JSON/kit 调度（pdfatool，3.6 MB）。
#  kit 已合并进同一个 pdfatool 二进制，五个命令入口共用一份代码。
#  没有 pip、没有 wheel、没有 cp312 绑定、没有 site-packages；装完多大就一直多大。
# ============================================================
set -eu

# Info-ZIP unzip 在 C/POSIX locale 下会把 UTF-8 条目名转义成 #Uxxxx 字面文件名；
# 解包前优先切到 UTF-8 locale，保证「用前必看.md」等中文名按原名落地。
if command -v locale >/dev/null 2>&1; then
  for _loc in C.UTF-8 C.utf8 en_US.UTF-8 UTF-8; do
    if locale -a 2>/dev/null | grep -qix "$_loc"; then
      LC_ALL="$_loc"; export LC_ALL
      break
    fi
  done
fi

VERSION="1.4.0"
CORE_PACKAGES="00-pdf-core 01-doc-convert"
OPTIONAL_PACKAGES="02-meta-optional 03-image-optional 04-utils-optional"

PREFIX=""
WITH_OPTIONAL=0
SKIP_TESTS=0
PACKAGES_DIR="${PACKAGES_DIR:-}"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

for arg in "$@"; do
  case "$arg" in
    --with-optional|--all) WITH_OPTIONAL=1 ;;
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

# ---- 定位五包：zip 或已解压目录均可 ----
find_packages() {
  for d in "$PACKAGES_DIR" "$HERE" "$HERE/dist" "$PWD" "$PWD/dist"; do
    [ -n "$d" ] || continue
    if [ -f "$d/00-pdf-core.zip" ] || [ -d "$d/00-pdf-core" ]; then
      (cd "$d" && pwd); return 0
    fi
  done
  return 1
}
PKG_DIR=$(find_packages) || die "找不到五包（00-pdf-core.zip 等）。把 zip 放到脚本同目录或 dist/ 下，或用 PACKAGES_DIR=<目录> 指定"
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
fi

mkdir -p "$PREFIX" "$BINDIR" 2>/dev/null || die "写不了 $PREFIX 或 $BINDIR：换用户前缀（如 ./install.sh \$HOME/.local）或用 sudo"
[ -w "$PREFIX" ] && [ -w "$BINDIR" ] || die "写不了 $PREFIX 或 $BINDIR：换用户前缀（如 ./install.sh \$HOME/.local）或用 sudo"

# ---- 按序解包到暂存区（保留 用前必看/tests 供自检与查阅）----
# 兜底：宿主已用非 UTF-8 解包器产出 #Uxxxx 字面名时，还原为 UTF-8 原名
restore_escaped_readme() {
  _p="$1"; _esc="#U7528#U524d#U5fc5#U770b.md"
  [ -f "$_p/$_esc" ] && mv -f "$_p/$_esc" "$_p/用前必看.md"
  return 0
}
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
    die "缺包: $p（必装核心 00–01 一个不能少；可选包用 --with-optional 时也必须在场）"
  fi
  restore_escaped_readme "$STAGE/packages/$p"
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
# 00 · PDF 全链路核心
# ============================================================
say "[00] PDF 核心：Ghostscript + ICC + veraPDF/JRE21 + qpdf + pdfatool(Zig+Go)"
mkdir -p "$PREFIX/doc-tools"
tar --no-same-owner -xzf "$SRC/00-pdf-core/tools/ghostscript/"ghostscript-*.tar.gz -C "$PREFIX/doc-tools"
GS_HOME=$(echo "$PREFIX"/doc-tools/ghostscript-*/)
GS_HOME="${GS_HOME%/}"
write_wrapper gs \
  "GS_HOME=\"$GS_HOME\"" \
  'LD_LIBRARY_PATH="$GS_HOME/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" GS_LIB="$GS_HOME/share/ghostscript/10.08.1/lib" exec "$GS_HOME/bin/gs" "$@"'
rm -rf "$PREFIX/jre21" "$PREFIX/verapdf" "$PREFIX/qpdf" "$PREFIX/pdfatool" "$PREFIX/kit"
cp -R --preserve=mode,timestamps "$SRC/00-pdf-core/runtime/jre21" "$PREFIX/jre21"
cp -R --preserve=mode,timestamps "$SRC/00-pdf-core/engine/verapdf" "$PREFIX/verapdf"
mkdir -p "$PREFIX/qpdf"
unzip -q -o "$SRC/00-pdf-core/engine/qpdf/"qpdf-*.zip -d "$PREFIX/qpdf"
mkdir -p "$PREFIX/pdfatool/lib"
cp "$SRC/00-pdf-core/pdfatool/pdfatool" "$PREFIX/pdfatool/pdfatool"
cp "$SRC/00-pdf-core/pdfatool/pdfx" "$PREFIX/pdfatool/pdfx"
cp "$SRC/00-pdf-core/pdfatool/catalog.json" "$PREFIX/pdfatool/catalog.json"
cp "$SRC/00-pdf-core/pdfatool/lib/libpdfium.so" "$PREFIX/pdfatool/lib/libpdfium.so"
cp "$SRC/00-pdf-core/pdfatool/"*.txt "$PREFIX/pdfatool/" 2>/dev/null || true
chmod +x "$PREFIX/verapdf/verapdf" "$PREFIX/qpdf/bin/qpdf" "$PREFIX/pdfatool/pdfatool" "$PREFIX/pdfatool/pdfx" "$PREFIX/jre21/bin/"* 2>/dev/null || true
write_wrapper verapdf "export JAVA_HOME=\"$PREFIX/jre21\"" "exec \"$PREFIX/verapdf/verapdf\" \"\$@\""
write_wrapper qpdf "exec \"$PREFIX/qpdf/bin/qpdf\" \"\$@\""

# ICC：优先包内 Ghostscript 自带，其次系统；都没有则明示 convert 不可用
ICC=""
for c in "$SRC/00-pdf-core/pdfa/srgb.icc" \
         "$GS_HOME/share/ghostscript/10.08.1/iccprofiles/srgb.icc" \
         /usr/share/color/icc/ghostscript/srgb.icc; do
  [ -f "$c" ] && { ICC="$c"; break; }
done
mkdir -p "$PREFIX/pdfa"
cp "$SRC/00-pdf-core/pdfa/PDFA_def.ps" "$PREFIX/pdfa/PDFA_def.ps"
cp "$SRC/00-pdf-core/pdfa/srgb.icc" "$PREFIX/pdfa/srgb.icc"
if [ -n "$ICC" ]; then
  sed "s|/ICCProfile (/usr/share/color/icc/ghostscript/srgb.icc)|/ICCProfile ($PREFIX/pdfa/srgb.icc)|" \
    "$SRC/00-pdf-core/pdfa/PDFA_def.ps" > "$PREFIX/pdfa/PDFA_def.ps"
  ICC="$PREFIX/pdfa/srgb.icc"
  say "pdfa convert 已绑定 ICC: $ICC"
else
  warn "没找到 srgb.icc（包内 Ghostscript 未带、系统也没有）：pdfa check/info 可用，convert 将不可用"
fi
# kit 已合并进 pdfatool；五个入口共用同一环境块与同一二进制
write_unified() { # $1=入口子命令（可空），$2=命令名
  [ -n "$1" ] && entry=" $1" || entry=""
  write_wrapper "$2" \
    "export VERAPDF_BIN=\"$BINDIR/verapdf\"" \
    "export QPDF_BIN=\"$BINDIR/qpdf\"" \
    "export GS_BIN=\"$BINDIR/gs\"" \
    "export PDFA_DEF=\"$PREFIX/pdfa/PDFA_def.ps\"" \
    "export ICC_PROFILE=\"\${ICC_PROFILE:-$ICC}\"" \
    "export EXIFTOOL_BIN=\"$BINDIR/exiftool\"" \
    "export PDFX_BIN=\"$PREFIX/pdfatool/pdfx\"" \
    "export PDFA_PREFIX=\"$PREFIX\"" \
    "exec \"$PREFIX/pdfatool/pdfatool\"$entry \"\$@\""
}
write_unified kit kit
write_unified pdfa pdfa
write_unified extract pdfa-extract
write_unified "" pdfatool

# ============================================================
# 01 · 文档转换与排版（Pandoc + Typst）
# ============================================================
say "[01] 文档转换与排版：Pandoc 3.15 + Typst"
rm -rf "$PREFIX/doc-tools/pandoc"; mkdir -p "$PREFIX/doc-tools/pandoc"
tar --no-same-owner -xzf "$SRC/01-doc-convert/tools/pandoc/"pandoc-*.tar.gz \
  -C "$PREFIX/doc-tools/pandoc" --strip-components=1
write_wrapper pandoc "exec \"$PREFIX/doc-tools/pandoc/bin/pandoc\" \"\$@\""
rm -rf "$PREFIX/doc-tools/typst"; mkdir -p "$PREFIX/doc-tools/typst"
tar --no-same-owner -xJf "$SRC/01-doc-convert/tools/typst/"typst-*.tar.xz \
  -C "$PREFIX/doc-tools/typst" --strip-components=1
write_wrapper typst "exec \"$PREFIX/doc-tools/typst/typst\" \"\$@\""

# ============================================================
# 可选包开关
# ============================================================
case " $SELECTED " in
  *" 02-meta-optional "*) HAVE_02=1 ;;
  *) HAVE_02=0 ;;
esac
case " $SELECTED " in
  *" 03-image-optional "*) HAVE_03=1 ;;
  *) HAVE_03=0 ;;
esac
case " $SELECTED " in
  *" 04-utils-optional "*) HAVE_04=1 ;;
  *) HAVE_04=0 ;;
esac

if [ "$HAVE_02" = 1 ]; then
  say "[02] ExifTool 13.68 / PDFBox 3.0.8（元数据引擎）"
  O="$SRC/02-meta-optional"
  rm -rf "$PREFIX/exiftool"; mkdir -p "$PREFIX/exiftool"
  tar --no-same-owner -xzf "$O/tools/exiftool/"Image-ExifTool-*.tar.gz -C "$PREFIX/exiftool" --strip-components=1
  rm -rf "$PREFIX/perl-runtime"; mkdir -p "$PREFIX/perl-runtime"
  cp -R --preserve=mode,timestamps "$O/runtime/perl/." "$PREFIX/perl-runtime/"
  write_wrapper exiftool \
    "PERL5LIB=\"$PREFIX/perl-runtime/perl-base\"" \
    "exec \"$PREFIX/perl-runtime/perl\" \"$PREFIX/exiftool/exiftool\" \"\$@\""
  rm -rf "$PREFIX/pdfbox"; mkdir -p "$PREFIX/pdfbox"
  cp -R --preserve=mode,timestamps "$O/tools/pdfbox/." "$PREFIX/pdfbox/"
  write_wrapper pdfbox-meta "exec \"$PREFIX/jre21/bin/java\" -cp \"$PREFIX/pdfbox:$PREFIX/pdfbox/*\" MetadataTool \"\$@\""
  write_unified meta pdfa-meta
else
  for cmd in exiftool pdfa-meta pdfbox-meta; do
    write_wrapper "$cmd" \
      "echo \"错误: $cmd 在 02-meta-optional 可选包里，本次未装。重跑 install.sh --with-optional；不要改用系统工具替代，结果会与本套对不上。\" >&2" \
      "exit 4"
  done
fi

if [ "$HAVE_03" = 1 ]; then
  say "[03] MozJPEG / oxipng（图像优化可选包）"
  O="$SRC/03-image-optional"
  tar --no-same-owner -xzf "$O/tools/image/mozjpeg/mozjpeg-4.1.1-linux-x86_64.tar.gz" -C "$PREFIX"
  for c in cjpeg djpeg jpegtran; do
    write_wrapper "$c" "exec \"$PREFIX/mozbin/$c\" \"\$@\""
  done
  rm -rf "$PREFIX/small-tools/oxipng"; mkdir -p "$PREFIX/small-tools/oxipng"
  tar --no-same-owner -xzf "$O/tools/image/"oxipng-*.tar.gz -C "$PREFIX/small-tools/oxipng" --strip-components=1
  write_wrapper oxipng "exec \"$PREFIX/small-tools/oxipng/oxipng\" \"\$@\""
else
  for cmd in cjpeg djpeg jpegtran oxipng; do
    write_wrapper "$cmd" \
      "echo \"错误: $cmd 在 03-image-optional 可选包里，本次未装。重跑 install.sh --with-optional；不要改用系统工具替代，结果会与本套对不上。\" >&2" \
      "exit 4"
  done
fi

if [ "$HAVE_04" = 1 ]; then
  say "[04] 7-Zip / jq / cmake 4.5.1 / ninja 1.13.2（通用辅助与构建可选包）"
  O="$SRC/04-utils-optional"
  mkdir -p "$PREFIX/small-tools/7zip"
  tar --no-same-owner -xJf "$O/tools/small/"7z*.tar.xz -C "$PREFIX/small-tools/7zip"
  cp "$O/tools/small/jq-linux-amd64" "$PREFIX/small-tools/jq"
  chmod +x "$PREFIX/small-tools/jq" "$PREFIX/small-tools/7zip/7zz"
  write_wrapper 7zz "exec \"$PREFIX/small-tools/7zip/7zz\" \"\$@\""
  write_wrapper 7z  "exec \"$PREFIX/small-tools/7zip/7zz\" \"\$@\""
  write_wrapper jq  "exec \"$PREFIX/small-tools/jq\" \"\$@\""
  rm -rf "$PREFIX/build-tools"; mkdir -p "$PREFIX/build-tools/cmake"
  cp -R --preserve=mode,timestamps "$O/tools/cmake/." "$PREFIX/build-tools/cmake/"
  cp "$O/tools/ninja/ninja" "$PREFIX/build-tools/ninja"
  chmod +x "$PREFIX/build-tools/cmake/bin/cmake" "$PREFIX/build-tools/ninja"
  write_wrapper cmake "exec \"$PREFIX/build-tools/cmake/bin/cmake\" \"\$@\""
  write_wrapper ninja "exec \"$PREFIX/build-tools/ninja\" \"\$@\""
else
  for cmd in 7z 7zz jq cmake ninja; do
    write_wrapper "$cmd" \
      "echo \"错误: $cmd 在 04-utils-optional 可选包里，本次未装。重跑 install.sh --with-optional；meson 不在本套（它是纯 Python 程序，本套已无 Python 运行时）。\" >&2" \
      "exit 4"
  done
fi

# ============================================================
# 自检：各包 tests/test_light.sh --strict + 关键命令冒烟
# ============================================================
if [ "$SKIP_TESTS" = 1 ]; then
  warn "已跳过自检（--skip-tests）"
else
  say "自检（各包 tests/test_light.sh --strict）"
  for p in $SELECTED; do
    PDFA_PREFIX="$PREFIX" PDFA_BINDIR="$BINDIR" sh "$SRC/$p/tests/test_light.sh" --strict \
      || die "$p 自检未通过"
  done
  # 零 AI / 零运行时闸门：本套不含模型权重、推理运行时，也不含 Python/Node 运行时
  for m in onnxruntime docling pymupdf4llm pymupdf_layout torch; do
    if [ -e "$PREFIX/py312" ] || [ -n "$(find "$PREFIX" -maxdepth 3 -name "*$m*" 2>/dev/null | head -1)" ]; then
      die "检测到 $m：本套应为零 AI（无模型/无推理运行时），包可能混入旧版，停下重下"
    fi
  done
  if find "$PREFIX" -maxdepth 4 -name "*.whl" 2>/dev/null | grep -q .; then
    die "安装前缀里出现 wheel：本套 1.3.2 起不带任何 Python wheel，包可能混入旧版"
  fi
  echo "零 AI / 零运行时闸门 OK（无 onnxruntime/docling/模型权重、无 wheel、无 py312）"
  say "命令冒烟"
  "$BINDIR/gs" --version >/dev/null && echo "gs OK"
  "$BINDIR/verapdf" --version 2>&1 | grep -qi verapdf || die "veraPDF 冒烟失败"
  echo "verapdf OK"
  "$BINDIR/qpdf" --version | head -1
  "$BINDIR/pandoc" --version | head -1
  "$BINDIR/pdfatool" version
  "$BINDIR/kit" list | grep -q "v$VERSION" && echo "kit OK (已与 pdfatool 合并)"
  "$PREFIX/pdfatool/pdfx" --help >/dev/null 2>&1 || true
  ( unset LD_LIBRARY_PATH; ldd "$PREFIX/pdfatool/pdfx" | grep -q 'libpdfium.so => .*lib/libpdfium.so' ) || die "pdfx 找不到 libpdfium.so"
  echo "pdfx rpath OK"
  [ -f "$PREFIX/pdfa/srgb.icc" ] || die "缺少包内 srgb.icc"
  "$BINDIR/pdfa" --help >/dev/null 2>&1 || true
  "$BINDIR/pdfa-extract" --help >/dev/null 2>&1 || true
  "$BINDIR/typst" --version
  if [ "$HAVE_02" = 1 ]; then
    "$BINDIR/exiftool" -ver | head -1
    [ -x "$PREFIX/perl-runtime/perl" ] || die "缺少包内 perl 运行时"
    "$BINDIR/pdfbox-meta" 2>&1 | grep -q "pdfbox-meta show" && echo "pdfbox-meta OK" || die "pdfbox-meta 冒烟失败"
    "$BINDIR/pdfa-meta" 2>&1 | grep -q "pdfa-meta show" && echo "pdfa-meta OK" || true
  fi
  if [ "$HAVE_03" = 1 ]; then
    "$BINDIR/oxipng" --version | head -1
  fi
  if [ "$HAVE_04" = 1 ]; then
    "$BINDIR/jq" --version
    "$BINDIR/cmake" --version | head -1
    "$BINDIR/ninja" --version
  fi
fi

echo
say "pdfa-offline-kit $VERSION 安装完成"
echo "  前缀: $PREFIX    命令目录: $BINDIR"
echo "  统一入口: kit <动词|代码> <文件>   （kit list 看全部，kit doctor 看缺件）"
echo "  核心命令: pdfa check|info|convert / pdfa-extract / verapdf / qpdf / gs / pandoc / typst / kit"
[ "$HAVE_02" = 1 ] && echo "  可选命令(02): pdfa-meta（元数据 show/set）/ exiftool / pdfbox-meta"
[ "$HAVE_03" = 1 ] && echo "  可选命令(03): cjpeg / djpeg / jpegtran / oxipng（图像优化）"
[ "$HAVE_04" = 1 ] && echo "  可选命令(04): 7z / jq / cmake / ninja（通用辅助与构建）"
[ "$WITH_OPTIONAL" != 1 ] && echo "  可选包未装：需要元数据/图像优化/构建工具时重跑并加 --with-optional"
case ":$PATH:" in
  *":$BINDIR:"*) ;;
  *) echo "  注意: $BINDIR 不在 PATH 里，先 export PATH=\"$BINDIR:\$PATH\"" ;;
esac
echo "  本套不需要 Python、也不需要系统 perl：自带 srgb.icc（convert 可用）"
[ "$HAVE_02" = 1 ] && echo "  已装 02 包：自带 perl 运行时（ExifTool 不依赖宿主 perl）"
echo "  平台底线：glibc >= 2.38（Ghostscript 10.08.1 二进制要求）"
