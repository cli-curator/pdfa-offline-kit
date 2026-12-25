# pdfa-offline-kit · v1.4.0

Offline PDF / document toolchain for Linux x86_64 (glibc >= 2.38). **Zero AI, zero Python runtime, zero Node, constant size after install.**

Self-written glue: Zig `pdfx` (pdfium C ABI text extraction + geometric markdown, 79 KB) + pure Go `pdfatool` (`CGO_ENABLED=0`, 3.6 MB). `kit` is merged into the same binary. Upstream engines (Ghostscript, veraPDF/JRE21, qpdf, Pandoc, Typst, ExifTool, MozJPEG, oxipng, cmake/ninja) are shipped as-is.

## Packages reclassified by function (2 core + 3 optional)

| Package | Required | Contents |
|---|---|---|
| `00-pdf-core.zip` | core 1/2 | Ghostscript + srgb.icc + PDFA_def.ps + veraPDF/JRE21 + qpdf + pdfatool/pdfx/libpdfium + kit |
| `01-doc-convert.zip` | core 2/2 | Pandoc 3.15 + Typst |
| `02-meta-optional.zip` | optional 1/3 | ExifTool + PDFBox + bundled perl |
| `03-image-optional.zip` | optional 2/3 | MozJPEG + oxipng |
| `04-utils-optional.zip` | optional 3/3 | 7-Zip + jq + cmake + ninja |

## Install from the v1.4.0 Release

Download the 5 zip files plus `install.sh` and `SHA256SUMS.txt` from [Release v1.4.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.4.0) into one directory, then:

```sh
sha256sum -c SHA256SUMS.txt
./install.sh "$HOME/.local/pdfa" --with-optional
export PATH="$HOME/.local/pdfa/bin:$PATH"
kit doctor
kit fix report.pdf
```

See [README.md](README.md) for the Chinese guide and [CHANGELOG.md](CHANGELOG.md) for the full version history. Older v1.0.x–v1.3.x releases (which bundled CPython / AI runtimes) remain tagged for reference only and are superseded by v1.4.0.
