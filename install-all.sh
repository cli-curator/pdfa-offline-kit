#!/bin/sh
# ============================================================
#  pdfa-offline-kit · 一键安装三个必装包（04 可选包需单独装）
#
#  用法:
#    sudo ./install-all.sh                  # 装到 /opt/pdfa-kit，命令进 /usr/local/bin
#    ./install-all.sh $HOME/.local          # 装到用户目录（免 root）
#    BINDIR=$HOME/bin ./install-all.sh      # 单独指定命令目录
#    TAG=v1.0.1 ./install-all.sh            # 指定其他发行版
#    SKIP_VERIFY=1 ./install-all.sh         # 跳过 sha256 校验（不推荐）
#
#  本地已有 zip 时优先用本地的（把三个 zip 放在当前目录即可离线安装）。
#
#  适用: Linux x86_64 + glibc >= 2.28 的标准发行版
#        （Ubuntu / Debian / RHEL / CentOS / Fedora / openSUSE）
#  不适用: 安卓 / Termux、Alpine 等 musl 系统、distroless/scratch 精简容器、ARM、macOS
# ============================================================
set -eu

REPO="cli-curator/pdfa-offline-kit"
TAG="${TAG:-v1.0.1}"
DEST="${1:-/opt/pdfa-kit}"
# 命令目录：显式给了 BINDIR 就用；装到默认前缀时进 /usr/local/bin；否则进 <前缀>/bin
if [ -n "${BINDIR:-}" ]; then
  :
elif [ "$DEST" = "/opt/pdfa-kit" ]; then
  BINDIR="/usr/local/bin"
else
  BINDIR="$DEST/bin"
fi
PKGS="01-python-runtime 02-pdf-libs 03-pdfa-engine"

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

case "${1:-}" in
  -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac

# ---------- 1. 平台闸门 ----------
say "检查平台"

[ "$(uname -s)" = "Linux" ] || die "仅支持 Linux（当前 $(uname -s)）"

ARCH=$(uname -m)
[ "$ARCH" = "x86_64" ] || die "仅支持 x86_64（当前 $ARCH）。本包内的 CPython 与 JRE 都是 x86_64 二进制，ARM/arm64 无法运行。"

# 安卓 / Termux：bionic libc，不是 glibc，二进制跑不起来
if [ -n "${ANDROID_ROOT:-}" ] || [ -n "${TERMUX_VERSION:-}" ] || [ -d /data/data/com.termux ]; then
  die "检测到安卓 / Termux 环境。本工具链依赖 glibc 与标准 Linux 文件布局，安卓上无法安装。
     安卓请改用桌面 Linux 机器或容器运行，手机只负责上传 PDF。"
fi

# musl（Alpine 等）：ldd 会报 musl，或存在 musl 动态链接器
if ldd --version 2>&1 | grep -qi musl || [ -e /lib/ld-musl-x86_64.so.1 ]; then
  die "检测到 musl libc（Alpine 等）。包内二进制链接 glibc，musl 下无法运行。
     请换 Debian/Ubuntu/RHEL 系，或在 Alpine 里装 gcompat 后用 glibc 容器。"
fi

# glibc 版本
GLIBC=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}')
if [ -z "$GLIBC" ]; then
  warn "无法读取 glibc 版本，跳过版本检查（若后续二进制报 GLIBC_x.xx not found 就是这里的问题）"
else
  MAJ=${GLIBC%%.*}; MIN=${GLIBC#*.}
  if [ "$MAJ" -lt 2 ] || { [ "$MAJ" -eq 2 ] && [ "$MIN" -lt 28 ]; }; then
    die "glibc $GLIBC 过低，需要 >= 2.28（Ubuntu 20.04 / Debian 10 起才满足）。"
  fi
  ok "Linux $ARCH · glibc $GLIBC"
fi

# 基础工具
for c in unzip tar; do
  command -v "$c" >/dev/null 2>&1 || die "缺少 $c，请先安装：apt install -y $c"
done
DL=""
if command -v curl >/dev/null 2>&1; then DL=curl
elif command -v wget >/dev/null 2>&1; then DL=wget
else die "缺少 curl 或 wget，无法下载安装包。也可把三个 zip 放在当前目录离线安装。"
fi

# ---------- 2. 准备目录 ----------
if [ "$(id -u)" -ne 0 ] && [ "$DEST" = "/opt/pdfa-kit" ]; then
  die "装到 $DEST 需要 root。请用 sudo，或指定用户目录：./install-all.sh \$HOME/.local"
fi

mkdir -p "$DEST" "$BINDIR"
DEST=$(cd "$DEST" && pwd)
BINDIR=$(cd "$BINDIR" && pwd)
ok "安装前缀 $DEST"
ok "命令目录 $BINDIR"

WORK=$(mktemp -d)
cleanup() { [ "${KEEP:-0}" = "1" ] || rm -rf "$WORK"; }
trap cleanup EXIT INT TERM

# ---------- 2.5 校验和清单 ----------
SUMS=""
if [ -f "./SHA256SUMS.txt" ]; then
  SUMS="./SHA256SUMS.txt"
  ok "使用本地 SHA256SUMS.txt"
else
  for ref in "$TAG" main; do
    u="https://raw.githubusercontent.com/$REPO/$ref/SHA256SUMS.txt"
    if [ "$DL" = curl ]; then
      curl -fsSL --connect-timeout 15 -o "$WORK/SHA256SUMS.txt" "$u" 2>/dev/null && { SUMS="$WORK/SHA256SUMS.txt"; break; }
    else
      wget -q --timeout=15 -O "$WORK/SHA256SUMS.txt" "$u" 2>/dev/null && { SUMS="$WORK/SHA256SUMS.txt"; break; }
    fi
  done
  if [ -n "$SUMS" ]; then ok "已取到校验清单（$ref）"; else warn "取不到 SHA256SUMS.txt，本次跳过校验和"; fi
fi

# ---------- 3. 逐个安装 ----------
get_pkg() {
  pkg="$1"
  if [ -f "./$pkg.zip" ]; then
    say "使用本地 $pkg.zip"
    cp "./$pkg.zip" "$WORK/$pkg.zip"
    return 0
  fi
  url="https://github.com/$REPO/releases/download/$TAG/$pkg.zip"
  say "下载 $pkg.zip（$TAG）"
  if [ "$DL" = "curl" ]; then
    curl -fL --retry 3 --connect-timeout 20 -o "$WORK/$pkg.zip" "$url" \
      || die "下载失败：$url"
  else
    wget -q --tries=3 -O "$WORK/$pkg.zip" "$url" || die "下载失败：$url"
  fi
}

verify_pkg() {
  pkg="$1"
  [ "${SKIP_VERIFY:-0}" = "1" ] && { warn "SKIP_VERIFY=1，跳过校验和"; return 0; }
  [ -n "$SUMS" ] || return 0
  command -v sha256sum >/dev/null 2>&1 || { warn "系统没有 sha256sum，跳过校验"; return 0; }
  want=$(awk -v f="$pkg.zip" '$2==f {print $1; exit}' "$SUMS")
  [ -n "$want" ] || { warn "$pkg.zip 不在校验清单里，跳过"; return 0; }
  got=$(sha256sum "$WORK/$pkg.zip" | awk '{print $1}')
  if [ "$want" != "$got" ]; then
    die "校验和不匹配：$pkg.zip
     期望 $want
     实际 $got
     文件可能在下载中损坏或被替换。请重跑本脚本；若这个 zip 是你自己改过的，用 SKIP_VERIFY=1 跳过校验。"
  fi
  ok "校验和一致 $(printf '%s' "$want" | cut -c1-12)…"
}

n=0
for pkg in $PKGS; do
  n=$((n + 1))
  printf '\n\033[1m############ %d/3  %s ############\033[0m\n' "$n" "$pkg"

  get_pkg "$pkg"
  [ -s "$WORK/$pkg.zip" ] || die "$pkg.zip 为空，下载可能被拦截"
  verify_pkg "$pkg"

  rm -rf "$WORK/$pkg"
  unzip -q -o "$WORK/$pkg.zip" -d "$WORK" || die "$pkg.zip 解压失败（文件可能损坏，重下）"
  [ -f "$WORK/$pkg/install.sh" ] || die "包里找不到 install.sh，包结构异常"

  ( cd "$WORK/$pkg" && BINDIR="$BINDIR" sh ./install.sh "$DEST" ) || die "$pkg 安装失败，已中止（前面装好的部分可重复执行本脚本覆盖）"

  rm -rf "$WORK/$pkg" "$WORK/$pkg.zip"
  ok "$pkg 完成"
done

# ---------- 4. 收尾验证 ----------
printf '\n\033[1m############ 验证 ############\033[0m\n'

PATH="$BINDIR:$PATH"
export PATH

V=$("$BINDIR/verapdf" --version 2>&1 | grep -i verapdf | head -1 || true)
[ -n "$V" ] || die "verapdf 不可执行，检查 $BINDIR/verapdf"
ok "$V"
Q=$("$BINDIR/qpdf" --version 2>&1 | head -1 || true)
[ -n "$Q" ] || die "qpdf 不可执行，检查 $BINDIR/qpdf"
ok "$Q"
"$BINDIR/python3.12" -c 'import pymupdf, pikepdf; print("pymupdf", pymupdf.__version__, "| pikepdf", pikepdf.__version__)' \
  || die "PDF 库导入失败"

if command -v gs >/dev/null 2>&1; then
  ok "Ghostscript 已就绪，pdfa convert 可用"
else
  warn "未检测到 Ghostscript：pdfa check 可用，pdfa convert 不可用。装它：apt install -y ghostscript"
fi

printf '\n\033[1;32m全部装好。\033[0m 命令目录：%s\n' "$BINDIR"
case ":$PATH:" in
  *":$BINDIR:"*) ;;
  *) warn "$BINDIR 不在 PATH 里，请加一行：export PATH=\"$BINDIR:\$PATH\"" ;;
esac

cat <<EOF

试一下：
  pdfa check  你的文件.pdf
  pdfa info   你的文件.pdf
  pdfa convert 输入.pdf 输出.pdf -f 2b

卸载：rm -rf $DEST $BINDIR/{pdfa,verapdf,qpdf,python3.12,pip3.12}
EOF
