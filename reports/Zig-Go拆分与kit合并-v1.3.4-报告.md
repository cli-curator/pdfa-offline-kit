# Zig/Go 拆分 + kit 合并 + 体积复核 · v1.3.4

遗留三步已全部落地，发布包：`/workspace/pdfa-offline-kit-v1.3.4/`。仍是 **Linux x86_64、glibc ≥ 2.38、全离线、零 AI、无 Python/Node**。

## 1. Zig 提取核心 + 纯 Go 胶水拆分

按约定分工，不搞一刀切：

| 层 | 实现 | 职责 | 体积 |
|---|---|---|---|
| Zig（`pdfx`） | Zig 0.17.1 编译，**工具链不进包** | 直连 `libpdfium.so` C ABI、复刻 PDFium `textextract`（rect 文本/首字符/字号）、视觉行合并、退化重复框剔除、几何 markdown | **71,760 B** |
| Go（`pdfatool`） | `CGO_ENABLED=0`，纯标准库 + 纯 Go `ledongthuc/pdf` | CLI、qpdf JSON、ExifTool 子进程、元数据、`kit` 调度、`gopdf` 交叉核对 | **3,633,314 B** |

关键实现细节：

- `pdfx` 的 RUNPATH 为 `$ORIGIN/lib:lib`，安装后可脱离 `LD_LIBRARY_PATH` 自解析 `libpdfium.so`；`pdfatool` 经 `ldd` 确认**不再链接 libpdfium**。
- 从 `golang.org/x/text/width` 导出 Unicode 宽字符/数字/空白范围表（212 行，二分查找）嵌入 Zig，使 `squash` / `bodySize` / `headingLevel` / `bulletText` 与旧版逐字节一致。
- 排错记录：`FPDFText_GetFontSize` 的 C 签名返回 `double` 而非 `float`，改为 `f64` 后大样本完全一致。
- `pdfatool/src/` 附带 Zig 与 Go 主源码，方便复查；Zig 工具链本体（185 MB + 229 MB）仍留在编译机，不进包。

**逐字节一致性验证**（107 页 `坡荣村人物志-v3.8-SynPA.pdf`，v1.3.3 对 v1.3.4）：

| 输出 | v1.3.3 | v1.3.4 | 结果 |
|---|---|---|---|
| `text` | 846,667 B | 846,667 B | `cmp` 逐字节一致 |
| `markdown` | 840,932 B | 840,932 B | `cmp` 逐字节一致 |
| `json` | 868,781 B | 868,781 B | `cmp` 逐字节一致 |
| `--backend gopdf` | 835,311 B | 835,311 B | `cmp` 逐字节一致 |

自写代码合计从 **16.70 MB**（14.29 + 2.41）降到 **3.70 MB**（3.63 + 0.072），**减少 78%**。

## 2. kit 合并进同一个 Go 二进制

- 独立 `kit` 二进制已删除，`kit` 全部能力（动词/短代码、flows、doctor、list/info、`--json/--dry/-v/-q/-o`）编入 `pdfatool`。
- `kit`、`pdfa`、`pdfa-extract`、`pdfa-meta`、`pdfatool` 五个 wrapper 共用同一环境块与同一个 `$PREFIX/pdfatool/pdfatool`，只差入口子命令。
- `catalog.json` 版本更新为 1.3.4，同时安装到 `$PREFIX/pdfatool/catalog.json` 供人/AI 直接读取；`kit list --json` 输出同源目录。
- 16 项 v1.3.3/v1.3.4 行为逐字节比对（含 `pdfa info/check`、`extract` 四种模式、`pdfa-meta show`、`kit md/text/json/cross/I1/C1/doctor`、107 页 markdown/json）**全部一致**；`kit fix` 转换 + 复验实测 `PASS PDF/A-2b`。

## 3. 体积口径复核（全部为实测净安装）

净安装 = 安装前缀剔除 `.pdfa-offline-kit-1.3.4` 解包暂存后的实际占用：

| 口径 | v1.3.3 | v1.3.4 | 变化 |
|---|---|---|---|
| 6 个 zip 合计 | 177.2 MiB | **172.6 MiB** | −4.6 MiB |
| 核心-only 净安装 | 342.4 MB | **330.0 MB** | −12.4 MB |
| 全量净安装 | 458.0 MB | **445.6 MB** | −12.4 MB |
| 核心-only 合计（含暂存） | 518.3 MB | **493.6 MB** | −24.7 MB |
| 全量合计（含暂存） | 697.8 MB | **673.1 MB** | −24.7 MB |

体积口径已统一：以后报告默认给「净安装」，并额外列出「含暂存」避免混淆。

## 验收清单

- 核心-only 与 `--with-optional` 全量两套全新安装均通过，各包 `tests/test_light.sh --strict` 全绿。
- 01 包自检新增两项断言：`pdfatool` 不得链接 `libpdfium`（cgo 闸门）、`pdfx` 的 rpath 可自解析。
- 全量 `ldd` 扫描无 `not found`；`SHA256SUMS.txt` 六个包全部 `OK`。
- 零 AI / 零 Python 闸门通过（无 onnxruntime/docling/模型权重、无 `*.whl`/`*.py`/`*.onnx`、无 py312）。
- 核心-only 下缺可选包时，`kit --json meta` 返回 `exit: 4` 且给出明确装包提示；未装包不会拿系统工具替代。

平台底线仍是 `Linux x86_64` + `glibc ≥ 2.38`（Ghostscript 10.08.1 要求）。
