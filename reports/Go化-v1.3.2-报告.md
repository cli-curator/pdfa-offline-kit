# Go 化 · v1.3.2 报告

**一句话**：三个 Python 脚本（808 行）编译成了一个 Go 二进制 `pdfatool`，PDF 引擎从 PyMuPDF 换成 pdfium。
整套不再需要 Python、不需要 Node、不含任何 wheel。压缩包 **430.8 → 219.8 MiB（−49%）**，净安装 **1285 → 502 MB（−61%）**。

## 一、提取质量先过关（你点头的前提）

同一份 107 页 `坡荣村人物志-v3.11-SynPA.pdf`，旧版（PyMuPDF）与新版（Go+pdfium）各跑一遍：

| 对比项 | PyMuPDF（旧） | Go + pdfium（新） |
|---|---|---|
| 逐页字符（去空白后） | 284,998 | 285,002 |
| 全文相似度 | — | **0.99999** |
| 正文基准字号 | 7.4pt | 7.4pt |
| 标题数（同一套几何规则） | 1,169 | 1,169 |
| markdown 字符数 | 287,515 | **287,515** |
| markdown 全文相似度 | — | **1.00000** |
| markdown 行数 | 4,879 | 4,879（123 行只差空白） |
| 耗时 | 0.79 s | 2.6 s |

差的那 4 个字查清是 pdfium 的毛病：行尾偶发吐一个**退化小框**（宽 2pt、文本是上一行后缀，
如“…没有那个念头。**头。**”）。判据 `框宽 < 0.5×字数×字号 且文本是当前行后缀` 就丢掉，107 页里 2 处，现已处理。

另外 pdfium 给的是"视觉行"（同一行字号一变就切段），按 `纵向重叠>50% 且水平间隙<1.0×字号` 并回行，
15,628 段 → 14,466 行（PyMuPDF 是 14,487 行）。

## 二、换成了什么

| 旧 | 新 |
|---|---|
| `pdfa.py` 382 行 + pikepdf | Go `pdfatool pdfa`，字体/XMP/页数/加密改走 `qpdf --json=1` + `qpdf --show-object`，输出逐字段一致 |
| `extract.py` 232 行 + PyMuPDF/pdfplumber/pdfminer | Go `pdfatool extract`，引擎 pdfium（Chrome 的 PDF 引擎，`libpdfium.so` 8.3 MB，BSD） |
| `metadata.py` 194 行 + piexif/mutagen/python-docx/EbookLib/pikepdf | Go `pdfatool meta`，引擎换包内 ExifTool（一个引擎覆盖 PDF/图片/音频/DOCX/EPUB） |
| Node 26 + pdf.js + canvas（287 MB） | **整包删除**，交叉核对改用 `--backend gopdf`（纯 Go 第二实现，15 MB 级） |
| CPython 3.12 + 40 多个 wheel | **全部删除** |

`pdfatool` 一个二进制带三个入口（install.sh 写成同名命令）：`pdfa` / `pdfa-extract` / `pdfa-meta`，
14.3 MB，`ldd` 只依赖 libc 与 libpdfium（rpath 到 `$ORIGIN/lib`，不用设 `LD_LIBRARY_PATH`）。

## 三、体积账

| | 1.3.0 | 1.3.1 | **1.3.2** |
|---|---|---|---|
| 压缩包合计 | 581.4 MiB | 430.8 MiB | **219.8 MiB** |
| 净安装（全装） | 1822 MB | 1285 MB | **502 MB** |
| 净安装（只装核心） | — | 1041 MB | **342 MB** |

| 包 | 1.3.1 | 1.3.2 |
|---|---|---|
| 00-runtime-core | 82.4 MB（含 CPython 57MB） | 19.4 MiB（只剩 gs/7zip/jq） |
| 01-pdfa-engine | 86.1 MB | 77.6 MiB（+ pdfatool 14.3MB + pdfium 8.3MB，−fonttools/Pillow 58MB） |
| 02-doc-data | 53.4 MB | 36.7 MiB（只剩 Pandoc） |
| 03/05 提取器 | 38 MB（PyMuPDF 等 30 个 wheel） | **0**（pdfatool 进了 01，元数据引擎改 03 包 9.2 MiB） |
| 03-pdfjs-libs | 56.8 MB | **删除** |
| 04-build-libs | 48 MB | **删除**（cmake/ninja 挪到 05，33 MB 解压 / 10.6 MiB 包） |
| 06-image-tools | 82 MB | 66.2 MiB（去 pyvips） |

包结构从 **7 个（5 核心 + 2 可选）** 变成 **6 个（3 核心 + 3 可选）**：
`00-runtime-core` / `01-pdfa-engine` / `02-doc-data` 必装；
`03-meta-tools-optional`（ExifTool+PDFBox）/ `04-image-tools-optional`（Typst+MozJPEG+oxipng）/ `05-build-tools-optional`（cmake+ninja）可选。

## 四、之前那两份清单终于做完了

**A 档（该砍的）**
| 项 | 结果 |
|---|---|
| CPython 运行时换 stripped（省 103 MB） | 不止：**整个运行时删了**（101 MB） |
| scipy 133 MB | 1.3.1 已删 |
| exiftool 的 `html/`+`t/`（964 条目，解压 11.2 MB） | ✅ 已剔，tar 8.4→5.7 MB |
| fonttools+Pillow（58 MB，只被自检 import） | ✅ 已删 |
| MuPDF.js WASM / mozbin | 本版树里本来就没有 wasm；mozbin 是 cjpeg/djpeg/jpegtran 三个真二进制，不能删 |

**B 档（该挪可选的）**
| 项 | 结果 |
|---|---|
| Node+pdf.js 287 MB | ✅ 删（被 Go 第二实现取代，不再是 287 MB 的包） |
| cmake 89 MB | ✅ 挪到 05 可选包，并裁掉 Help/doc/cpack/ctest（−13 MB） |
| docling 那套 AI | 1.3.1 已整条删（你要零 AI，保持） |

## 五、边界（都是明示，不冒充）

1. **pyvips 没了**：它是 libvips 的 Python 绑定，本套已无 Python。libvips 源码仍在 04 包 `source/image/`，需要时自己编译；图片常用操作由 MozJPEG/oxipng/ExifTool 覆盖。
2. **meson 没了**：纯 Python 程序。cmake+ninja 在 05 包。
3. **pdfminer.six / pdfplumber 没了**：它们与 PyMuPDF 是两套独立实现。现在交叉核对靠 `--backend gopdf`（纯 Go，只有文本没有坐标，质量弱于 pdfium），**它只做交叉核对，不出 markdown**。
4. **MuPDF 源码没了**（原来在 04 包"备查"），引擎换成 pdfium，附 LICENSE 与 NOTICE。
5. **pdfa-meta 需要 ExifTool + 系统 perl**（03 包）。只装核心时 `pdfa-meta` 会给出明确指引并 `exit 4`。
6. 无 OCR、markdown 不猜表格——与 1.3.1 相同，没变。
7. 空白归一：连续空白折叠为一个；中日韩字符之间的单空格会被去掉（pdfium 在字距拉开的行会补空格，PyMuPDF 不补）。这只影响空白，不动字符内容。

## 六、怎么验

```sh
cd pdfa-offline-kit-v1.3.2
PACKAGES_DIR=. ./install.sh /tmp/inst --with-optional     # 6 包全装 + 6 份自检 + 零 AI 闸门
export PATH=/tmp/inst/bin:$PATH
pdfa-extract 坡荣村人物志-v3.11-SynPA.pdf --format markdown | head
pdfa check    坡荣村人物志-v3.11-SynPA.pdf      # ✅ PASS 3b
pdfa info     坡荣村人物志-v3.11-SynPA.pdf      # 3 字体全嵌入，pdfa_claim PDF/A-3B
pdfa-meta show 坡荣村人物志-v3.11-SynPA.pdf
```

已实测：全装自检通过；只装核心通过；断网（`unshare -n`）提取正常；元数据写入后原稿仍 `PASS 3b`。
