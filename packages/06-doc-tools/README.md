# 06 - Document tools (optional)

Typst, Pandoc and Ghostscript for offline document production on Linux x86_64.
No system package manager and no root are required when installing into a
user-writable prefix. Only PDF/A checking does not need this package;
PDF/A conversion needs Ghostscript, and typesetting/conversion pipelines
need Typst/Pandoc.

| Component | Version | Source |
|---|---|---|
| Typst | 0.15.1 | Official release `typst-x86_64-unknown-linux-musl.tar.xz`, sha256 `a6d077d0a95eed5a2eba715b2dae06be954f624ccbf85758a03f389ded33118c` |
| Pandoc | 3.15 | Official release `pandoc-3.15-linux-amd64.tar.gz`, sha256 `b1b952cf00581713d9141f571b1855bc40fc766061ea97e51bba6f48efa0ddac` |
| Ghostscript | 10.08.1 | Official `gs_10.08.1_amd64_snap.tgz` (sha256 `54b2f1316127cafc02e5d474a6433831fb71efdcb2187474077c8e0f0abcf714`, SHA512 verified against official `SHA512SUMS`); the snap payload tree (`usr/local/bin/gs`, `usr/local/share/ghostscript`, bundled X11/CUPS libraries) is re-packed as `ghostscript-10.08.1-linux-x86_64.tar.gz` (sha256 `07dc76243ad643cc8f23f1870137aaf06e6fdc7ce382b80bd308c8de4e0181ca`) so it runs without snapd |

```sh
unzip 06-doc-tools.zip
cd 06-doc-tools
BINDIR=$HOME/.local/bin ./install.sh $HOME/.local
typst --version && pandoc --version && gs --version
```

Notes: Ghostscript still links a few common system libraries (libc, libstdc++,
libuuid, libbsd); X11/CUPS libraries are bundled. Typst (musl) and Pandoc are
self-contained. Licenses remain those of the upstream projects (see the
COPYING/LICENSE files inside each tool tree).
