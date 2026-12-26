# 版本演进

| 版本 | 定位 | zip 合计 | 净安装（核心 / 全量） | 报告 |
|---|---|---|---|---|
| v1.0.5 / 2026.12 | 早期 Python + Node + AI 单体包 | 542 MB（单体） | — | 归档于 `releases/archive/legacy/` |
| v1.3.1 | 去 AI 化 | 431 MB（7 包） | — | [去AI化-v1.3.1-报告.md](reports/去AI化-v1.3.1-报告.md) |
| v1.3.2 | 全 Go 化，删 CPython/Node/wheel | 219.8 MiB | 342 / 502 MB | [Go化-v1.3.2-报告.md](reports/Go化-v1.3.2-报告.md) |
| v1.3.3 | 修复开箱问题、补齐有效依赖、清死源码、引入 `kit` | 177.2 MiB | 342.4 / 458.0 MB | [修复与依赖体检-v1.3.3-报告.md](reports/修复与依赖体检-v1.3.3-报告.md) |
| v1.3.4 | Zig/Go 拆分 + `kit` 合并进单二进制 | 172.6 MiB | 330.0 / 445.6 MB | [Zig-Go拆分与kit合并-v1.3.4-报告.md](reports/Zig-Go拆分与kit合并-v1.3.4-报告.md) |
| v1.3.5 | Zig 严谨写法加固 + 零泄漏单测 | 172.6 MiB | 330.1 / 445.6 MB | [Zig严谨写法加固-v1.3.5-报告.md](reports/Zig严谨写法加固-v1.3.5-报告.md) |
| **v1.4.0** | **按功能重切 5 包，修正分类错位（当前正式版）** | **172.6 MiB** | **374.5 / 445.6 MB** | [功能分类重切-v1.4.0-报告.md](reports/功能分类重切-v1.4.0-报告.md) |

> 净安装口径剔除 `install.sh` 解包暂存目录 `.pdfa-offline-kit-<版本>/`；含暂存口径见各版本报告。v1.4.0 核心-only 增大是因为 Typst 从可选图像包归入必装文档转换包，全量体积不变。

## v1.4.0（当前）

按功能重切，解决 v1.3.x 历史演进造成的分类错位：

| 旧包 | 新包 | 变更 |
|---|---|---|
| 00-runtime-core + 01-pdfa-engine | `00-pdf-core`（必装 1/2） | Ghostscript、srgb.icc、PDFA_def.ps、JRE21、veraPDF、qpdf、pdfatool、pdfx、kit 合并为单一 PDF 全链路核心，消除 `C2 convert` 跨包耦合 |
| 02-doc-data + 04 包的 Typst | `01-doc-convert`（必装 2/2） | Pandoc + Typst 同属「文档 → 文档/PDF」，Typst 从图像包移出；`catalog.json` 中 G1 分组由「图片」纠正为「文档」 |
| 03-meta-tools-optional | `02-meta-optional`（可选 1/3） | 内容与定位本就准确，仅改编号，自带 perl 不变 |
| 04 包的 MozJPEG + oxipng | `03-image-optional`（可选 2/3） | 纯图像优化，不再混入排版工具 |
| 00 包的 7z/jq + 05-build-tools-optional | `04-utils-optional`（可选 3/3） | 通用辅助与构建工具独立归拢，不再塞进必装核心；B1 分组由「构建」改为「通用辅助」 |

同步重编内嵌 `catalog.json` 的 `pdfatool`（1.4.0），重写 `install.sh`、五包自检与 `用前必看.md`。两套全新安装全绿，与 v1.3.5 的 107 页 `text`/`markdown`/`json`/`gopdf` 及主要命令输出**逐字节一致**（仅 `kit doctor` 按新包名显示，属预期差异）。

**v1.4.0 后续修正（不升版本、五包 SHA256 不变）**：`install.sh` 在非 UTF-8 locale 下会被 Info-ZIP `unzip` 把 `用前必看.md` 解成 `#Uxxxx` 字面名并误报缺文件，现改为安装前自动切 UTF-8 locale + `#Uxxxx` 兜底还原；新增 `check-packages.sh` 发布自检。详见 [用前必看文件名编码问题-修复说明.md](reports/用前必看文件名编码问题-修复说明.md)。

## v1.3.5

按 Zig/Rust 严谨写法加固 `pdfx.zig`：精确错误集合 `PdfxError`（含 `OutOfMemory`）、`?T` 替代 `-1`/`0`/`bool` 哨兵、`Format` 枚举 + 穷尽 `switch`、8 处入口 `assert`、`defer`/`errdefer` 对称释放、显式 `+%`/`+|` 溢出语义。新增 9 个伴生 `zig test` + `std.testing.allocator` 零泄漏单测（Debug / ReleaseSafe 全绿），单测实际抓到并修掉 2 处隐性泄漏与 1 处冗余临时分配。`pdfx` 80,656 B；与 v1.3.4 的 107 页 `text`/`markdown`/`json`/`gopdf` 及 `kit` 输出**逐字节一致**。Zig 工具链仍不进发布包。

## v1.3.4

- Zig `pdfx` 接手 pdfium C ABI、文本提取、行合并、几何 markdown；RUNPATH `$ORIGIN/lib`，不需要 `LD_LIBRARY_PATH`。
- `pdfatool` 重编为 `CGO_ENABLED=0` 纯 Go（3,633,314 B），不再链接 pdfium；`ledongthuc/pdf` 仅作 `gopdf` 交叉核对。
- 独立 `kit` 二进制删除，五个入口（`kit`/`pdfa`/`pdfa-extract`/`pdfa-meta`/`pdfatool`）共用同一二进制与环境块。
- 自写代码 16.70 MB → 3.70 MB（−78%）。

## v1.3.3

- 修复 `pdfa convert` 缺 `srgb.icc` 开箱失败：01 包自带 7.6 KB ICC，wrapper 改为 `${ICC_PROFILE:-<包内路径>}`。
- 修复 `install.sh` 漏拷 ICC、清空用户 `ICC_PROFILE` 的问题。
- 03 包补齐 ExifTool 所需 bundled perl 基础运行时（约 9 MB），不再依赖系统 perl。
- 经 `ldd` 核实 qpdf 的 12 个 `.so` 全部由 rpath 加载，保留；删除编不了的 `source/image/`（47 MB）和重复源码 `mozjpeg-4.1.5.tar.gz`（2.3 MB）。
- 新增 `kit` 中央管理器（短代码 + 动词 + 文件优先 + flows + `--json` + `--dry` + 拼写纠错）；统一 `-o` 语义，组合流程失败即停。
- 更正文档 glibc 门槛为 ≥ 2.38。

## v1.3.2

- 三个 Python 脚本合一为 Go 二进制 `pdfatool`；删 CPython 3.12.16（101 MB）、全部 wheel（约 330 MB）、Node 26 + pdf.js + canvas（287 MB）、MuPDF 源码与 exiftool 文档/测试。
- 包结构由 7 包收敛为 3 必装 + 3 可选；`pdfa info` 改走 `qpdf --json=1`。
- 107 页样本逐页逐字符比对：PyMuPDF 与 Go+pdfium 去空白后差 4 字（pdfium 行尾退化小框，已过滤），最终 markdown 字符数 287,515 对 287,515，标题数 1,169 对 1,169，相似度 1.00000。

## v1.3.1

- 从 v1.3.0 中清出整条 AI 链：`onnxruntime 1.32.0`（78 MB）、PyMuPDF 2.2 内嵌 19 个 `.onnx`（48.9 MB）、`pymupdf4llm`/`pymupdf_layout` 空壳、Docling 四包及 numpy/pandas/scipy/networkx 等孤儿依赖。
- PyMuPDF 降级为 1.26.7（无依赖），自实现按字号/行宽的 `pymupdf_markdown()`；安装脚本与自检加入零 AI 闸门。
