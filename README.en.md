# PDF/A Offline Kit · v1.3.0 (bundles 00–05)

**English** · [中文](README.md)

**v1.3.0 reorganizes the offline bundles as 00–05 — six bundles in total (00–04 are the core bundles, 05 is optional) — turning a clean Linux x86_64 box into a working PDF workstation.** No network, no `apt`, no `pip install`: download the release assets, verify their SHA256 sums, run one `install.sh`, and get a verdict from a single `pdfa check` command.

![pdfa check → FAIL, convert → re-check PASS (real output)](docs/demo.png)

> **Runs on:** standard x86_64 Linux distributions (Ubuntu / Debian / RHEL / CentOS / Fedora / openSUSE, glibc ≥ 2.28, with a full POSIX userland).
>
> **Does not run on:** Android / Termux, musl-based systems such as Alpine, distroless or similarly stripped containers, ARM / arm64, macOS, or Windows.
>
> ⚠️ **None of the engines here are ours.** veraPDF, qpdf, CPython and the other components are redistributed exactly as upstream shipped them; our work is the offline packaging and the wrapper scripts. Per-item provenance and licensing are in [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md), and the full text of every license is in the `licenses/` directory inside the archives.

## v1.3.0 assets (9 files)

Download: [Release v1.3.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0) (Latest)

| File | Size | Contents |
| --- | --- | --- |
| `00-runtime-core.zip` | 78.6 MB | 00 · Runtime core (core bundle) |
| `01-pdfa-engine.zip` | 82.1 MB | 01 · PDF/A engine (core bundle) |
| `02-doc-data.zip` | 81.3 MB | 02 · Document data (core bundle) |
| `03-pdfjs-libs.zip` | 80.5 MB | 03 · PDF.js libraries (core bundle) |
| `04-build-libs.zip` | 79.7 MB | 04 · Build libraries (core bundle) |
| `05-extract-image-optional.zip` | 179 MB | 05 · Image extraction (optional bundle, download if needed) |
| `install.sh` | 17.4 KB | Installer script |
| `manifest.json` | 2.68 KB | Asset manifest |
| `SHA256SUMS.txt` | 674 Bytes | SHA256 checksums |

> The 01–06 bundle scheme used up to v1.2.0 is superseded by the v1.3.0 00–05 scheme. Bundle numbers do not correspond between the two schemes — do not mix assets from different versions.

## Download, verify, install

1. From [Release v1.3.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0), download the core bundles `00`–`04` plus `install.sh`, `manifest.json` and `SHA256SUMS.txt`; add the optional bundle `05` if you need image extraction. Put everything in one directory.
2. Verify the SHA256 sums before installing (`--ignore-missing` skips the optional bundle 05 if you did not download it):

```bash
sha256sum -c --ignore-missing SHA256SUMS.txt
```

3. Run the installer:

```bash
chmod +x install.sh
./install.sh
```

The bundled `manifest.json` is the authoritative asset list.

## Usage

```bash
pdfa check file.pdf                 # checks PDF/A-2b by default, prints a PASS/FAIL verdict
pdfa check --flavour 2b file.pdf
```

**The most common pitfall: unembedded fonts.** A PDF with unembedded fonts fails every PDF/A flavour. If `pdfa check` reports FAIL, look at the font entries in the report first — embed the fonts and re-check instead of trying other flavours at random.

## Platform requirements (important)

- x86_64 architecture, a standard Linux distribution with glibc ≥ 2.28.
- Not supported: Android / Termux, musl-based systems (e.g. Alpine), distroless or similarly stripped containers, ARM / arm64, macOS, Windows.

## None of this is ours

veraPDF, qpdf, CPython and the other engines and runtimes are redistributed exactly as their upstream projects shipped them, and remain the copyright of their respective authors and organizations; our work is offline packaging, verification and wrapper scripts. Full provenance, versions and licensing are in [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md).

**Licensing note:** veraPDF is dual-licensed under AGPLv3 / MPLv2. Before using it in a commercial or closed-source setting, assess the copyleft obligations of the AGPL; this repository's packaging and redistribution are not legal advice.

## Mirrors

- GitHub (asset downloads): https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0
- Codeberg (code and documentation mirror): https://codeberg.org/YUMMRED-PAN/pdfa-offline-kit
