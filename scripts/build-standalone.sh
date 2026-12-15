#!/usr/bin/env bash
# 把 01 / 02 / 03 / 04 四个包合成一个自包含的单包 zip（首次离线部署用）。
#
#   bash scripts/build-standalone.sh [dist目录] [输出目录]
#   默认 dist=./dist  out=./dist
#
# 产物：pdfa-offline-kit-standalone-<版本>.zip
# 注意：各包内容本身已压缩，合包几乎不减小体积，总量约 320 MB。

set -euo pipefail

DIST="${1:-./dist}"
OUT="${2:-./dist}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
DIST="$(cd "$DIST" && pwd)"
VER="${VER:-$(gh release view --json tagName -q .tagName 2>/dev/null | sed 's/^v//')}"
VER="${VER:-$(python3 -c 'import json;print(json.load(open("manifest.json"))["version"])' 2>/dev/null || echo "0.0.0")}"
PKGS=(01-python-runtime 02-pdf-libs 03-pdfa-engine 04-optional-crypto)
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

for p in "${PKGS[@]}"; do
  [ -f "${DIST}/${p}.zip" ] || { echo "缺少 ${DIST}/${p}.zip"; exit 1; }
done

echo "==> 解包到暂存目录"
for p in "${PKGS[@]}"; do
  unzip -q "${DIST}/${p}.zip" -d "$STAGE"
done

cat > "$STAGE/install.sh" <<'EOS'
#!/bin/sh
# ============================================================
#  PDF/A Offline Kit · 单包安装（Linux x86_64）
#  用法: sudo ./install.sh [前缀]        默认 /opt
#        BINDIR=$HOME/bin ./install.sh $HOME/.local   → 免 root
#  内含 01 运行时 + 02 PDF 库 + 03 引擎，按顺序自动装完
# ============================================================
set -eu
PREFIX="${1:-/opt}"
BINDIR="${BINDIR:-/usr/local/bin}"
HERE=$(cd "$(dirname "$0")" && pwd)

for d in 01-python-runtime 02-pdf-libs 03-pdfa-engine; do
  printf '\n\033[1;36m==== %s ====\033[0m\n' "$d"
  BINDIR="$BINDIR" sh "$HERE/$d/install.sh" "$PREFIX"
done

# 00 是可选包：国密 SM2/SM3/SM4。只做 PDF/A 校验不需要，默认不装。
if [ "${WITH_CRYPTO:-0}" = "1" ]; then
  printf '\n\033[1;36m==== 04-optional-crypto（可选） ====\033[0m\n'
  BINDIR="$BINDIR" sh "$HERE/04-optional-crypto/install.sh" "$PREFIX"
fi

printf '\n\033[1;32m[✓]\033[0m 三个组件都装好了\n'
printf '    命令: %s/pdfa   （如不在 PATH，请把 %s 加入 PATH）\n' "$BINDIR" "$BINDIR"
printf '    自检: pdfa check 你的文件.pdf\n'
printf '    需要国密 SM2/SM3/SM4 时：WITH_CRYPTO=1 重跑本脚本，或单独装 04-optional-crypto\n'
EOS
chmod +x "$STAGE/install.sh"

cat > "$STAGE/README.md" <<'EOS'
# PDF/A Offline Kit · 单包版

一个 zip 装完：Python 运行时 + 26 个 PDF 库 + veraPDF/qpdf 引擎（另带可选 04：6 个加密 / 国密库）。

```sh
unzip pdfa-offline-kit-standalone-*.zip
cd pdfa-offline-kit-standalone
sudo ./install.sh                 # 装到 /opt
# 或免 root：
BINDIR=$HOME/.local/bin ./install.sh $HOME/.local
```

装完 `pdfa check your.pdf` 即可。

**需要国密 SM2/SM3/SM4**（电子签章、公文流转等）时加一个开关：

```sh
WITH_CRYPTO=1 sudo ./install.sh
```

包里已经带了 `04-optional-crypto`（可选，默认不装），不装不影响 PDF/A 校验。

**`05-pdf-image`（PDF 图片处理工具链）不在单包里**，需要时单独下 `05-pdf-image.zip`。

**与分开发行的区别**：内容完全相同，只是把四个包合成一个，适合首次离线部署。
日常升级只需替换 03 包，不必重下这 320 MB。
EOS

NAME="pdfa-offline-kit-standalone-${VER}"
rm -rf "$STAGE/$NAME"
mkdir -p "$STAGE/$NAME"
for item in 01-python-runtime 02-pdf-libs 03-pdfa-engine 04-optional-crypto install.sh README.md; do
  mv "$STAGE/$item" "$STAGE/$NAME/"
done
mkdir -p "$OUT"
rm -f "${OUT}/${NAME}.zip"
( cd "$STAGE" && zip -qr "${OUT}/${NAME}.zip" "$NAME" )

sz=$(stat -c%s "${OUT}/${NAME}.zip")
echo "==> ${OUT}/${NAME}.zip  ($((sz/1048576)) MB)"
sha256sum "${OUT}/${NAME}.zip"
