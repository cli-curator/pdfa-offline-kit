# pdfa-offline-kit v1.3.1 · 去 AI 化报告

**一句话**：你说得对，v1.3.0 里确实混进了 AI——一个推理运行时 + 一套版面模型 + 一个文档 AI 管线，它们还拖进来 numpy/pandas/scipy 一串"孤儿"。整条链已经拔掉，换成纯几何的古法实现。**压缩包 581 → 431 MiB（−150.6 MiB，−25.9%），装完 2.44 → 1.75 GB（−690 MB），site-packages 865 → 329 MB（−62%）。**

---

## 一、AI 到底在哪（不是"有个 AI 功能"，是三个 AI 组件）

| 位置 | 东西 | 它是什么 | 装完占 |
|---|---|---|---|
| `03-pdfjs-libs`（**必装核心**） | `onnxruntime 1.32.0` | ONNX 推理运行时。03 自己一行都没用，只因为"共享依赖放核心"才躺在这儿 | 78 MB |
| `05-extractors-optional` | `pymupdf 2.2` | 2.0 起改造成"layout-aware document engine **for AI**"，内置 `pymupdf/layout/onnx/*` 版面/表格分析，硬依赖 onnxruntime | 116 MB |
| `05` | `pymupdf_layout 2.2`、`pymupdf4llm 2.2` | 各 **1 KB 的空壳 wheel**，里面只有 METADATA，真正代码在上面那个 2.2 里 | — |
| `05` | `docling_core / docling_parse / docling_slim / doclang` | Docling 文档 AI 管线（版面识别 + 模型） | 约 51 MB |

证据（都是实测，不是猜）：

- `pymupdf-2.2.dist-info/METADATA` 的 `Requires-Dist` 里明写：`onnxruntime`、`pymupdf-layout==2.2`、`pymupdf_layout==2.2`、`pymupdf4llm==2.2`、`networkx`、`numpy`、`psutil`、`tabulate`、`pyyaml`。
- 同一份 METADATA 第 63 行：*"PyMuPDF is a layout-aware document engine for AI… Since version 2.0, its ML-based layout analysis turns PDFs and Office files into high-quality Markdown for RAG and agents"*，并挂着 `huggingface.co/artifex-software`。
- wheel 里实测带 **19 个 `.onnx` 权重，48.9 MB**（`layout_rf2.4.1.onnx`、`table_grid_model_v1.onnx`、`ocr_decision_model.onnx`…）；`pymupdf/layout/` 目录 50 MB 代码。
- 拿旧版跑一遍（107 页）：打印 `Warning: RapidOCR is missing. Install for much improved OCR results.`，并在 `~/.cache/Microsoft/DeveloperTools/.onnxruntime/` 写缓存。

**"每看一个就越来越大"的来源**就是这些：权重 49 MB 直接塞进包、推理运行时 78 MB 跟着核心包走、运行期再写缓存/再提示装 RapidOCR 那类附加模型。它不是一个"开关"，是体积的地基。

## 二、被 AI 拖进来的"孤儿"（AI 走了，它们就没主了）

全仓 grep 过：没有任何脚本 import 它们，只有旧自检在断言它们存在。

| 包 | 移除 | 轮子合计 |
|---|---|---|
| 02 | numpy、pandas(+dateutil+tzdata)、networkx、pyyaml、rdflib、tabulate、protobuf、flatbuffers、psutil、deprecation、filetype | 32.4 MB |
| 04 | scipy（138 MB 装完） | 35.3 MB |
| 05 | pydantic / pydantic_core / pydantic_settings / typer / rich / pygments / rtree / requests / urllib3 / certifi / idna / tqdm / python-dotenv / markdown_it_py / mdurl / latex2mathml / jsonref / langcodes / pluggy / shellingham / annotated_* / typing_inspection | 约 20 MB（23 个包，Docling 的 CLI/配置层） |

## 三、换成什么古法

| 旧 | 新 | 说明 |
|---|---|---|
| `pymupdf 2.2` | **`pymupdf 1.26.7`** | 1.x 是纯 MuPDF 绑定，**`Requires-Dist` 一个都没有**：不要 numpy、不要 onnxruntime、不要 networkx。装完 60 MB（原 116 MB） |
| `pymupdf4llm.to_markdown()` | `extract.py` 里的 `pymupdf_markdown()` | 纯排版几何：按字符数加权求正文字号中位数 → 字号比 ≥1.6/1.3/1.12 出 `#`/`##`/`###`，行首 `•·●1.` 出列表，其余按行合并成段（中日韩直接连、西文补空格），页间空行。**不猜表格、不调模型、不写缓存、结果可复现** |
| `docling` 后端 | 删掉 | 提取后端剩 `pymupdf` / `pdfplumber` / `pdfminer`，三个都是文字层解析，本来就够 |
| 元数据（piexif/mutagen/python-docx/EbookLib/PDFBox） | 不动 | 这部分从来就不靠 AI |
| `onnxruntime` | 删掉 | 03 回归"只有 Node + pdf.js + canvas" |

**速度顺带变了**：同一份 107 页文件，旧 `pymupdf4llm.to_markdown` 用时 **72.9 s**，新的几何 markdown **0.79 s**（快 92 倍），字符量 333,755 → 297,757（两边字符数有差，是它对空白/换行和它自己加的表格管道、提示行的取舍不同；正文段落两边都在）。

## 四、数字

| | v1.3.0 | v1.3.1 | 变化 |
|---|---|---|---|
| 压缩包合计（7 包） | 581.4 MiB | 430.8 MiB | **−150.6 MiB / −25.9%** |
| 核心 00–04 | 402.2 MiB | 312.2 MiB | −90.0 MiB / −22.4% |
| `02-doc-data.zip` | 81.3 | 50.9 | −37.3% |
| `03-pdfjs-libs.zip` | 80.5 | 54.2 | −32.7% |
| `04-build-libs.zip` | 79.7 | 46.4 | −41.8% |
| `05-extractors-optional.zip` | 97.5 | 36.8 | **−62.2%** |
| 装完前缀（00–06 全装） | 2437 MB | 1747 MB | **−690 MB** |
| site-packages | 865 MB | 329 MB | **−536 MB / −62%** |

## 五、怎么自己验（三条）

```sh
# 1) 装上后任何地方都找不到 AI 运行时（安装脚本的"零 AI 闸门"已经跑过一遍）
python3.12 -c "import onnxruntime"   # 必须 ModuleNotFoundError
python3.12 -c "import docling"       # 必须 ModuleNotFoundError

# 2) 提取器版本是 1.x 纯 MuPDF 绑定
pdfa-extract --help | head -3
python3.12 -c "import fitz; print(fitz.__version__)"   # 1.26.7

# 3) 断网也能跑（实测 unshare -n 下 107 页出 841,785 字节）
unshare -n pdfa-extract 你的文件.pdf --format markdown | wc -c
```

安装脚本 `install.sh` 装完会多打一行：

```
零 AI 闸门 OK（onnxruntime/docling/pymupdf4llm/pymupdf_layout/torch 均不存在）
```

03 和 05 的 `tests/test_light.py` 里也各有一组同样的断言（`FORBIDDEN` 列表），谁把 AI 包塞回来，自检直接 FAIL。

## 六、边界（说清楚，不冒充）

- **没有 OCR**：扫描件、纯图片 PDF 提取为空。这是零 AI 的代价，明示接受。
- **markdown 不猜表格**：不画管道表，只按字号/行宽出标题、列表、段落。要表格结构就自己按 `page.get_text("dict")` 坐标算，代码里留了钩子。
- **不再有"AI 摘要/版面理解"那类能力**：本来也不该在一个离线 PDF/A 校验工具里。
- 06（pyvips/ExifTool/MozJPEG/oxipng/Typst）、01（veraPDF/JRE/qpdf/pdfa）、00（CPython/Ghostscript/7z/jq）**逐字节没动**，只改了版本号与说明。

## 七、文件

`pdfa-offline-kit-v1.3.1/`：`00-runtime-core.zip` … `06-image-tools-optional.zip`、`install.sh`、`manifest.json`（含 `zero_ai` 字段与移除清单）、`SHA256SUMS.txt`。

- 四个包重打：`02-doc-data`、`03-pdfjs-libs`、`04-build-libs`、`05-extractors-optional`（05 拆掉 30 个 wheel、换进 1 个）
- 00 / 01 / 06 内容没动，只把文档里的版本号改成 1.3.1 后重新压了一次
- 装法不变：`PACKAGES_DIR=... ./install.sh <前缀> --with-optional`
