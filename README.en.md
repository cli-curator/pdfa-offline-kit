# PDF/A Offline Kit · three bundles

**English** · [中文](README.md)

![pdfa check → FAIL, convert → re-check PASS (real output)](docs/demo.png)

> ⚠️ **None of the engines here are ours.** veraPDF belongs to the veraPDF Consortium, qpdf to Jay Berkenbilt, CPython to the Python Software Foundation, and the 30 Python libraries to their respective authors. What we did is **collect, verify provenance, package, and write a thin usable shell**.
>
> The original code is **1,680 lines** (1,319 in the three required bundles + 161 in optional 04 + 148 in optional 05 + 52 in optional 06), itemised in [What we actually wrote](#what-we-actually-wrote).

**Three required offline bundles (plus one optional) that turn a clean Linux x86_64 box into a working PDF workstation.**

> **Runs on:** standard x86_64 Linux (Ubuntu / Debian / RHEL / CentOS / Fedora / openSUSE, glibc ≥ 2.28, with a real shell and `unzip`/`tar`).
> **Does not run on:** Android / Termux, Alpine and other musl systems, distroless images, ARM / arm64, macOS, Windows. See [Platform requirements](#platform-requirements).
>
> **Can your AI platform use it?** (chat-only assistants, API-only sandboxes, platforms without file upload, office-only agents — all four fail, for different reasons) → [`docs/PLATFORMS.en.md`](docs/PLATFORMS.en.md)

No network, no `apt`, no `pip install` reaching out to the internet. Download, unzip, run one `install.sh`, and you can:

- Tell whether a PDF is **PDF/A** — and when it is not, point to **which clauses of ISO 19005** it violates
- **Convert** ordinary PDFs to PDF/A (1b / 2b / 3b), then re-validate automatically
- Inspect a PDF's internals: embedded fonts, OutputIntent, XMP metadata
- Render, extract text, merge/split, edit metadata

Under the hood: **veraPDF 1.30.4** (the reference PDF/A validator) + **Ghostscript** + **qpdf 12.4.3** + **PyMuPDF / pikepdf**.

> **This repository is independent of `PDF-Toolchain`** (the DeepSeek Harness plugin): no shared code, no shared release, no dependency. That one is a plugin runtime; this one is an archival toolchain. They install to different prefixes and never overwrite each other.

---

## Three required bundles + three optional

Install in order. Each bundle self-tests on install, so you know immediately whether it worked. The first three are required; `04` (crypto / SM2-SM4) and `05` (PDF image toolchain) are optional — skip both if you only check or convert PDF/A files.

| # | Bundle | Contents | Size | SHA256 |
|---|---|---|---|---|
| 01 | `01-python-runtime.zip` | CPython 3.12.16 + pip toolchain | 59 MB | `fa156bb1…ef442` |
| 02 | `02-pdf-libs.zip` | 26 PDF wheels (PyMuPDF / pikepdf / pypdf / pdfminer / fonttools …) | 151 MB | `4f0734bc…38de00` |
| 03 | `03-pdfa-engine.zip` | veraPDF 1.30.4 + trimmed JRE 21 + qpdf 12.4.3 + the `pdfa` command | 100 MB | `a17db5f6…250147` |
| 04 | `04-optional-crypto.zip` | **optional**: 6 wheels (pynacl / zstandard / gmssl / pycryptodomex / cffi / pycparser) — encryption, signing, SM2/SM3/SM4 | 9 MB | `af213619…3c81c9` |
| 05 | `05-pdf-image.zip` | **optional**: PDF image toolchain — pyvips + prebuilt libvips 8.18.8 (with MozJPEG) + ExifTool 13.68 + 8 source tarballs | 93 MB | `31696314…9e472` |
| 06 | `06-doc-tools.zip` | **optional**: document tools — Typst 0.15.1 + Pandoc 3.15 + Ghostscript 10.08.1, no system package manager | 70 MB | `e6f75961…ae3c` |

> **Don't want four downloads?** There is also a standalone bundle `pdfa-offline-kit-standalone-1.2.0.zip` (320 MB): packages 01–04 plus one `./install.sh` (`04` is skipped by default; add `WITH_CRYPTO=1` to include it). The separate `install-all.sh` covers only 01/02/03 — install 04 on its own if you need it. `05` and `06` are not in the standalone; download them separately. Best for a first offline deploy — routine upgrades still only need the 03 bundle.

Full checksums in [`manifest.json`](manifest.json).

**Why three?** A single 320 MB archive is slow to download, restarts from zero on failure, and forces you to take everything. Split, each bundle stays under 200 MB — a broken 01 does not cost you 03.

---

## Quick start

**Option 1: one command (recommended)**

```bash
curl -fsSLO https://raw.githubusercontent.com/cli-curator/pdfa-offline-kit/main/install-all.sh
sudo sh install-all.sh                 # installs to /opt/pdfa-kit, commands into /usr/local/bin
# no root: sh install-all.sh $HOME/.local   → commands into $HOME/.local/bin
```

The script checks the platform first (Linux / x86_64 / glibc ≥ 2.28, not Android, not musl), then downloads the three required bundles, **verifies them against `SHA256SUMS.txt`**, installs each and runs its self-test. Any failure stops immediately — no half-installed environment left behind. If the three zips are already in the current directory they are used first, so this works fully offline (`SKIP_VERIFY=1` skips the checksum if you modified a bundle).

**Option 2: install the three required bundles by hand**

```bash
for p in 01-python-runtime 02-pdf-libs 03-pdfa-engine; do
  curl -LO https://github.com/cli-curator/pdfa-offline-kit/releases/latest/download/$p.zip
  unzip -q $p.zip && (cd $p && sudo ./install.sh)
done
```

Need encryption or SM2/SM3/SM4? Install the optional bundle separately:

```bash
curl -LO https://github.com/cli-curator/pdfa-offline-kit/releases/latest/download/04-optional-crypto.zip
unzip -q 04-optional-crypto.zip && (cd 04-optional-crypto && sudo ./install.sh)
```

**Try it**

```bash
pdfa check your-file.pdf
```

Installing into your home directory without root:

```bash
BINDIR=$HOME/bin ./install.sh $HOME/.local
```

**The only system dependency you may need to add by hand** is Ghostscript — validation does not need it, **conversion does**:

```bash
apt install -y ghostscript      # Debian / Ubuntu
dnf install -y ghostscript      # RHEL / Fedora
```

Bundle 03's installer detects it and says so explicitly rather than failing silently.

---

## What each bundle does

### 01 · Python runtime

A standalone CPython 3.12 that never touches the system Python. You get `python3.12` and `pip3.12`.

9 self-tests: version, interpreter path, standard library (json/sqlite3/ssl/zlib/hashlib/xml/urllib), writable site-packages, pip, TLS ≥ 1.2, gzip round-trip.

### 02 · PDF Python libraries

26 pre-built wheels. 12 self-tests that **actually run the chain**: build a PDF → render to PNG → extract text → rewrite metadata with pikepdf → read page count with pypdf → extract text again with pdfminer → list fonts with fonttools.

The four dependencies most often missed are included: `numpy`, `networkx`, `onnxruntime`, `pyyaml`. PyMuPDF 2.2 aborts `pip install` if any one is missing — which is where many "minimal" bundles quietly die.

### 04 · Optional crypto & compression

**Install only if you need encryption, signing, or SM2/SM3/SM4 processing. Skip it if you only check or convert PDF/A files.**

6 wheels: `pynacl`, `zstandard`, `gmssl`, `pycryptodomex` (gmssl's hard dependency) plus `cffi` and `pycparser`. 6 self-tests that actually run: Ed25519 sign/verify, SecretBox round-trip, zstd round-trip, SM3 standard vector, SM4 ECB/CBC round-trip, SM2 sign/verify (including rejection of a tampered message).

It does not change how 01/02/03 behave; without it, `pdfa check` and `pdfa convert` work exactly the same.

### 05 · PDF image toolchain

**For "pull images out of a PDF, recompress them, read EXIF, convert colour space". Skip it if you only check or convert PDF/A files.**

pyvips 3.2.0 + prebuilt libvips 8.18.8 (with MozJPEG), ExifTool 13.68 (a pure Perl script, unpack and run), plus eight source tarballs — libvips 8.19.0 / MozJPEG 4.1.5 / lcms2 2.17 / libwebp 1.5.0 / libtiff 4.7.0 / libexif 0.6.25 / libxml2 2.14.6 / nasm 2.16.03 — for building trellis or sharp_yuv yourself.

6 self-tests that actually run: import and versions, JPEG round-trip, MozJPEG trellis taking effect (540 B → 345 B), four output formats, `exiftool -ver`, source tarballs present. Requires `perl` on the system; `sharp_yuv` is not in the 8.18.8 prebuilt — build 8.19.0 yourself if you need it, as the README says. No pretending.

It does not change how 01/02/03/04 behave.


### 03 · PDF/A engine

veraPDF + a trimmed JRE (`jlink`, 347 MB → 60 MB) + qpdf + the `pdfa` command.

Self-test is **bidirectional**: a bundled non-compliant PDF must come back `FAIL`, then Ghostscript converts it to PDF/A-2b and it must come back `PASS`. A test that only ever reports failure proves nothing.

```bash
pdfa check  file.pdf                 # validate, level auto-detected
pdfa check  dir/ or bundle.zip       # batch
pdfa check  file.pdf -f 2b           # force a level
pdfa info   file.pdf                 # structural report (needs 02)
pdfa convert in.pdf out.pdf -f 2b    # convert + re-validate
```

---

## Reading the validation output

```
❌ FAIL  1b  /path/a.pdf
        3 failed rules: 6.3.4-1, 6.2.3.3-3, 6.7.2-1
```

Those rule numbers are **ISO 19005 clause numbers**:

| Prefix | Section | Typical cause |
|---|---|---|
| 6.1.x | File structure | Encryption, broken cross-reference table |
| 6.2.x | Graphics and colour | Missing OutputIntent, unlabelled colour space |
| 6.3.x | Fonts | **Fonts not embedded** (by far the most common) |
| 6.7.x | Metadata | Missing XMP, `pdfaid:part` inconsistent with the actual level |

Do not try to fix these one by one — font embedding and colour spaces are effectively impossible to patch by hand. Run `pdfa convert` and re-validate instead.

---

## Three traps (all of them hit us)

1. **Levels are not interchangeable.** A PDF/A-2b file validated against `-f 1b` will always `FAIL` — 2b is based on PDF 1.7, 1b requires PDF 1.4. Confirm which level you actually need before reading a FAIL as a defect.

2. **Ghostscript must be given `--permit-file-read=<absolute ICC path>`.** Without it, gs **silently downgrades** to a plain PDF and leaves a single line in the log, `PDF/A processing aborted` — easy to misread as success. `pdfa.py` hard-codes this flag.

3. **Conversion is not lossless.** gs re-embeds fonts and flattens transparency; visual detail can change. Always write to a new directory in batch runs, never overwrite the originals.

---

## External stress test (four rounds, all fixed)

In December 2026 an external AI agent (Meta's Muse) found this repository on its own, downloaded all three bundles, ran them on a cloud VM and filed three defect reports in a row. A fourth issue — a missing dependency — surfaced later during a real install. All four reproduced and are fixed:

| # | Symptom | Root cause | Fixed in |
|---|---|---|---|
| MUSE-001 | A compliant PDF/A-4f file judged ERROR; Type0 fonts reported as not embedded | `ua1`/`ua2` missing from the level list; font check never followed `DescendantFonts` | v1.0.2 |
| MUSE-002 | A PDF with several fonts: `pdfa info` reported only one | `id(obj.objgen)` used as key — temporary tuple addresses get reused; direct objects always carry `(0,0)` | v1.0.3 |
| MUSE-003 | Large-file validation OOM-killed, with no visible reason | JVM heap default too small; parser-level `OOM`/`Exception`/`Error` lines swallowed by the `WARNING` filter | v1.0.4 |
| MUSE-004 | After installing 02, `import nacl` / `import zstandard` raised ModuleNotFoundError | `pynacl`/`zstandard` missing from 02's requirements; and the third interpreter lookup in `install.sh` matched Ubuntu 24.04's system Python 3.12.3, so the wheels landed in the system environment | v1.0.5 |

Every fix has a matching assertion in the self-test scripts (`test_pdfa_engine.py` 11/11, `test_pdf_libs.py` 14/14); the per-report record lives in [Releases](https://github.com/cli-curator/pdfa-offline-kit/releases).

---

## Platform requirements

**This is for ordinary Linux servers and desktops, not for phones.**

Two layers: whether the **operating system** can install it (below), and whether the **AI platform running it** can execute shell commands (see [`docs/PLATFORMS.en.md`](docs/PLATFORMS.en.md)). Both must pass.

| | Requirement |
|---|---|
| **Architecture** | `x86_64` (amd64). ARM / arm64 / Apple Silicon not supported |
| **OS** | Standard Linux: Ubuntu 20.04+ / Debian 11+ / RHEL 8+ / CentOS Stream / Fedora / openSUSE |
| **C library** | **glibc ≥ 2.28** (Ubuntu 22.04 ships 2.35, RHEL 8 ships 2.28 — both fine) |
| **Base tools** | `sh`, `unzip`, `tar`, `curl` or `wget` (checked by `install-all.sh`) |
| **Privileges** | root for `/opt`; none for a home-directory install |
| **Disk** | ~311 MB for the three required bundles (~320 MB with the optional 04, ~413 MB with 05 too), ~730 MB installed |
| **Ghostscript** | only for `pdfa convert` (`apt install -y ghostscript`); validation does not need it |

### Explicitly unsupported

| Environment | Why it fails |
|---|---|
| **Android / Termux** | Android uses bionic libc, not glibc. These are x86_64 + glibc dynamically linked binaries — the ABI does not match, so you get `GLIBC_x.xx not found` or `Exec format error`. Upload the PDF and compute on a desktop |
| **Alpine / musl** | musl is not ABI-compatible with glibc binaries; you would need a gcompat layer or a different distribution |
| **distroless / scratch / slim containers** | No shell, no `unzip`/`tar`, no glibc toolchain — `install.sh` cannot run |
| **WSL1** | The kernel compatibility layer lacks syscalls the JRE needs; WSL2 works |
| **macOS / Windows** | The binaries are Linux ELF, and the scripts use `uname`/`/proc` to detect the platform |

`install-all.sh` checks **Linux → x86_64 → not Android → not musl → glibc ≥ 2.28** at startup and exits on the first failure, so you never end up half-installed. Individual `install.sh` scripts only check Linux + x86_64, which is why **`install-all.sh` is the recommended path**.

## Repository layout

```
.
├── install-all.sh                one-shot installer for the three required bundles (platform gate + sha256 verification)
├── SHA256SUMS.txt                checksums for all five bundles, optional 04 / 05 included (usable with sha256sum -c)
├── README.md                     Chinese
├── README.en.md                  English (this file)
├── manifest.json                 machine-readable bundle manifest (with sha256)
├── scripts/check-release.sh      post-release check: all five bundles on `latest` + hash match
├── THIRD-PARTY-NOTICES.md        third-party licences
├── LICENSE
├── docs/
│   ├── PLATFORMS.md              supported / unsupported environments (Chinese)
│   └── PLATFORMS.en.md           same, in English
└── packages/
    ├── 01-python-runtime/        install.sh / test_python_runtime.py / README
    ├── 02-pdf-libs/              install.sh / test_pdf_libs.py / requirements.txt / README
    ├── 03-pdfa-engine/           install.sh / test_pdfa_engine.py / scripts/pdfa.py / README
    ├── 04-optional-crypto/       install.sh / test_optional_crypto.py / requirements.txt / README (optional)
    ├── 05-pdf-image/             install.sh / test_pdf_image.py / requirements.txt / README (optional)
    └── 06-doc-tools/             install.sh / test_doc_tools.py / README (optional)
```

The repository holds scripts and documentation only — **all binaries live in [Releases](../../releases)**. To modify a script or rebuild a bundle, edit it and run the matching `packages/*/test_*.py`.

## This is not our software

**Nothing in the three required bundles or the three optional bundles is our own work.** Every file is an upstream artefact, verbatim; we added an installer and a command wrapper.

### Upstream verification (each file compared against the official value)

| Component | Version | File | How it was checked | Result |
|---|---|---|---|---|
| **CPython** | 3.12.16 | `cpython-3.12.16+20261210-x86_64-unknown-linux-gnu-install_only.tar.gz` | against python-build-standalone `20261210/SHA256SUMS` | ✅ match |
| **26 wheels** | see `requirements.txt` | `*.whl` | against the official PyPI digest, one by one | ✅ 26/26 match |
| **qpdf** | 12.4.3 | `qpdf-12.4.3-bin-linux-x86_64.zip` | against the same-named asset on `qpdf/qpdf` v12.4.3 | ✅ match |
| **veraPDF** | 1.30.4 | `verapdf-installer.zip` | against `software.verapdf.org/rel/verapdf-installer.zip` | ✅ match |
| **JRE** | 21.0.13.1 | `jre-21-vera/` | trimmed by us with `jlink` from Temurin JDK 21 | ⚠️ **derived, not an upstream artefact** |

That last row matters: **we trimmed this JRE ourselves.** Upstream Temurin JDK is 347 MB; `jlink` drops compilers, debuggers, docs and sources to leave 60 MB. It is neither "verbatim upstream" nor "software we wrote" — it is a **derived file produced by an upstream tool from upstream output**.

### What we actually wrote

| File | Lines | Purpose |
|---|---|---|
| `install-all.sh` | 205 | one-shot install of the three required bundles, platform gate + sha256 verification |
| `packages/03-pdfa-engine/scripts/pdfa.py` | 382 | the `pdfa check / info / convert` glue layer |
| `packages/03-pdfa-engine/test_pdfa_engine.py` | 311 | bundle 03 self-test (6 checks) |
| `packages/02-pdf-libs/test_pdf_libs.py` | 151 | bundle 02 self-test (12 checks) |
| `packages/01-python-runtime/test_python_runtime.py` | 97 | bundle 01 self-test (9 checks) |
| `packages/03-pdfa-engine/install.sh` | 90 | installs veraPDF / JRE / qpdf |
| `packages/01-python-runtime/install.sh` | 44 | installs CPython |
| `packages/02-pdf-libs/install.sh` | 39 | installs the wheels |
| `packages/04-optional-crypto/install.sh` | 42 | installs the crypto wheels (optional bundle) |
| `packages/04-optional-crypto/test_optional_crypto.py` | 119 | bundle 04 self-test (6 checks) |
| `packages/05-pdf-image/install.sh` | 62 | installs the image libraries + ExifTool (optional bundle) |
| `packages/05-pdf-image/test_pdf_image.py` | 86 | bundle 05 self-test (6 checks) |
| `packages/06-doc-tools/install.sh` | 34 | installs Typst/Pandoc/Ghostscript (optional) |
| `packages/06-doc-tools/test_doc_tools.py` | 18 | bundle 06 self-test |

The first eight belong to the three required bundles and add up to **1,319 lines**; the two 04 files add **161 lines**; the two 05 files add **148 lines**; the two 06 files add **52 lines**; **1,680 lines** in total.

`scripts/PDFA_def.ps` **is a sample file shipped with Ghostscript**; we changed one line to point at an absolute ICC path. Not our work either.

### So where is the value

Not in the code. In three things:

1. **Skipping the collection** — veraPDF ships an interactive installer, qpdf needs a platform-appropriate build, 26 wheels carry a dependency closure, CPython has to be built standalone. Assembling that takes half a day.
2. **Verified provenance** — the table above can be re-checked by you. A random "all-in-one" bundle from a file host cannot offer that.
3. **A closed loop that was actually run** — `FAIL` → convert → `PASS`, verified on real files: two large real PDFs (127 pages / 18.0 MB, 158 pages / 4.4 MB) both validated as PDF/A-3b, in about 21 s and 12 s. Not "it installed, so it works".

One sentence: **someone else's engines, plus a usable shell.** The shell is labour, but it is not invention.

---

## Licence

**MIT covers only the 1,680 lines of scripts and documentation we wrote.** The third-party components inside the bundles keep their own licences — **check each one before any commercial redistribution**, see [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md).

The two most common traps:

- **PyMuPDF is AGPL-3.0** — bundle it into a service you offer to others and AGPL obliges you to open-source that service. Internal use is fine.
- **veraPDF is dual GPLv3 / MPLv2** — choose MPLv2 to avoid GPL's copyleft reach.

Looking for "the author"? Go upstream. There is only a curator here.
