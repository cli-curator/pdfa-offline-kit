#!/bin/sh
# 06 - Document tools (optional): typst + pandoc + ghostscript, Linux x86_64
# Usage: ./install.sh [prefix]   default /opt ; BINDIR=$HOME/.local/bin ./install.sh $HOME/.local
# No system package manager, no root required when prefix/BINDIR are user-writable.
set -eu
PREFIX="${1:-/opt}"
BINDIR="${BINDIR:-/usr/local/bin}"
HERE=$(cd "$(dirname "$0")" && pwd)
say() { printf '==> %s\n' "$*"; }
die() { printf '[x] %s\n' "$*" >&2; exit 1; }
[ "$(uname -s)" = "Linux" ] || die "Linux only"
[ "$(uname -m)" = "x86_64" ] || die "x86_64 only"
mkdir -p "$PREFIX/doc-tools" "$BINDIR"
say "typst 0.15.1"
mkdir -p "$PREFIX/doc-tools/typst"
tar --no-same-owner -xJf "$HERE/tools/typst-x86_64-unknown-linux-musl.tar.xz" -C "$PREFIX/doc-tools/typst" --strip-components=1
ln -sf "$PREFIX/doc-tools/typst/typst" "$BINDIR/typst"
say "pandoc 3.15"
mkdir -p "$PREFIX/doc-tools/pandoc"
tar --no-same-owner -xzf "$HERE/tools/pandoc-3.15-linux-amd64.tar.gz" -C "$PREFIX/doc-tools/pandoc" --strip-components=1
ln -sf "$PREFIX/doc-tools/pandoc/bin/pandoc" "$BINDIR/pandoc"
say "ghostscript 10.08.1"
tar --no-same-owner -xzf "$HERE/tools/ghostscript-10.08.1-linux-x86_64.tar.gz" -C "$PREFIX/doc-tools"
cat > "$BINDIR/gs" <<EOF
#!/bin/sh
GS_HOME="$PREFIX/doc-tools/ghostscript-10.08.1"
LD_LIBRARY_PATH="\$GS_HOME/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}" GS_LIB="\$GS_HOME/share/ghostscript/10.08.1/lib" exec "\$GS_HOME/bin/gs" "\$@"
EOF
chmod +x "$BINDIR/gs"
say "self-test"
"$BINDIR/typst" --version
"$BINDIR/pandoc" --version | head -1
"$BINDIR/gs" --version
say "06 installed: typst / pandoc / gs in $BINDIR"
