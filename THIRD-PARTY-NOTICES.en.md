# Third-party licence notices

> ## First, plainly: this repository contains no software of our own
>
> **Every binary and library** inside the three bundles is an upstream artefact, verbatim. What we wrote is 977 lines of installer, self-test and `pdfa.py` glue.
>
> Every upstream file's SHA256 was checked against the official release:

| Component | Version | How it was checked | Result |
|---|---|---|---|
| CPython | 3.12.16 | python-build-standalone `20261210/SHA256SUMS` | ✅ match |
| 26 wheels | see `requirements.txt` | official PyPI digest, one by one | ✅ 26/26 match |
| qpdf | 12.4.3 | same-named asset on GitHub `qpdf/qpdf` v12.4.3 | ✅ match |
| veraPDF | 1.30.4 | `software.verapdf.org/rel/verapdf-installer.zip` | ✅ match |
| **JRE** | 21.0.13.1 | **trimmed by us with `jlink` from Temurin JDK 21** | ⚠️ derived |

**The JRE row matters**: it is neither an upstream verbatim file nor our software — it is a derived file produced by an upstream tool from upstream output. Temurin JDK is 347 MB; `jlink` removes compilers, debuggers, docs and sources, leaving 60 MB. The GPLv2+CE obligations travel with the derivation, so redistribution still requires offering the corresponding source (the official Temurin sources suffice).

---

This repository (the scripts under `packages/` and `pdfa.py`) is **MIT** licensed.
The third-party components inside the three bundles keep their own licences — **verify each one before distribution or commercial use**.

## Runtime

| Component | Version | Licence | Notes |
|---|---|---|---|
| CPython | 3.12.16 | PSF License 2.0 | Freely redistributable, keep the copyright notice |
| OpenJDK (Temurin) | 21.0.13.1 | GPLv2 + Classpath Exception | Trimmed via `jlink`; the trimmed output is still bound by GPLv2+CE |
| Node.js | 24.24.0 / 26.15.0 | MIT | Not used by our installers, carried verbatim |

## PDF engines

| Component | Version | Licence | Notes |
|---|---|---|---|
| **veraPDF** | 1.30.4 | **GPLv3 / MPLv2 dual** | Pick one. GPLv3 requires offering corresponding source on distribution |
| **qpdf** | 12.4.3 | Apache-2.0 | Keep the NOTICE and licence text |
| MuPDF (source) | 1.28.6 | AGPL-3.0 | Source kept for reference only, not compiled into any bundle |

## Python libraries

| Component | Version | Licence |
|---|---|---|
| **PyMuPDF** | 2.2 | **AGPL-3.0** |
| pikepdf | 10.18.3 | MPL-2.0 |
| pypdf | 7.3.1 | BSD-3-Clause |
| pdfminer.six | 20260107 | MIT |
| fonttools | 4.69.1 | MIT |
| Pillow | 13.0.0 | MIT-CMU |
| lxml | 6.2.1 | BSD-3-Clause |
| rdflib | 7.6.0 | BSD-3-Clause |
| numpy | 2.5.5 | BSD-3-Clause |
| networkx | 3.7 | BSD-3-Clause |
| onnxruntime | 1.32.0 | MIT |
| pyyaml | 6.0.4 | MIT |
| defusedxml | 0.7.1 | PSF-2.0 |
| cryptography | 51.0.1 | Apache-2.0 / BSD-3-Clause |
| remaining transitive dependencies | — | permissive: MIT / BSD / Apache-2.0 |

## Optional bundle 06 components

| Component | Licence | Notes |
|---|---|---|
| Typst 0.15.1 | Apache-2.0 | Official binary, verbatim |
| Pandoc 3.15 | GPL-2.0-or-later | Official binary, verbatim |
| Ghostscript 10.08.1 | **AGPL-3.0** | Official snap payload re-packed, no snapd needed; system package also works |

## Things to watch

**PyMuPDF is AGPL-3.0.** If your product serves third parties over a network and uses PyMuPDF, AGPL may require you to publish the entire service's source. For closed-source commercial use, buy a commercial licence from Artifex, or switch to `pypdf` + `pdfminer.six` (BSD/MIT) — they ship in the same wheel set, so if they are sufficient you avoid AGPL entirely.

**veraPDF is GPLv3/MPLv2 dual.** Choosing MPLv2 limits the disclosure obligation to veraPDF's own modifications and does not reach your code — usually the easier path.

**Ghostscript is AGPL-3.0.** Validation does not need it; the moment you use `pdfa convert`, the AGPL constraints apply.

The above is a licence summary, not legal advice. Consult counsel or read the upstream licences before formal distribution.

---

## How to verify all of this yourself

```bash
# CPython
curl -fsSL https://github.com/astral-sh/python-build-standalone/releases/download/20261210/SHA256SUMS \
  | grep '3.12.16+20261210-x86_64-unknown-linux-gnu-install_only.tar.gz'

# qpdf
curl -fsSL -o /tmp/q.zip https://github.com/qpdf/qpdf/releases/download/v12.4.3/qpdf-12.4.3-bin-linux-x86_64.zip
sha256sum /tmp/q.zip

# veraPDF
curl -fsSL -o /tmp/v.zip https://software.verapdf.org/rel/verapdf-installer.zip
sha256sum /tmp/v.zip

# the 26 wheels: compare against digests.sha256 in each PyPI package's JSON
curl -fsSL https://pypi.org/pypi/pikepdf/json | python3 -c \
  "import sys,json;[print(i['filename'],i['digests']['sha256']) for i in json.load(sys.stdin)['urls']]"
```

If all four match, the files you hold are the ones upstream published.
