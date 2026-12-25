# pdfa-offline-kit · 发布仓库

Linux x86_64 全离线 PDF / 文档工具链。**零 AI、零 Python、零 Node、装完体积恒定**。

- 当前正式版：**v1.4.0**（`latest -> releases/v1.4.0`），按功能重切为 5 包
- 平台底线：Linux x86_64，glibc ≥ 2.38（Ghostscript 10.08.1 要求）
- 架构分工：Zig `pdfx` 负责 pdfium C ABI 文本提取与几何 markdown；纯 Go（CGO_ENABLED=0）`pdfatool` 负责 CLI、元数据、qpdf JSON 与 `kit` 中央管理器。`kit` 已合并进同一个二进制。

## 从 GitHub Release 安装（推荐）

到 [Release v1.4.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.4.0) 下载 5 个 zip、`install.sh` 与 `SHA256SUMS.txt`，放在同一目录：

```sh
sha256sum -c SHA256SUMS.txt
./install.sh "$HOME/.local/pdfa" --with-optional
export PATH="$HOME/.local/pdfa/bin:$PATH"
```

> 本仓库 clone 后只含脚本与文档，zip 二进制随 Release 分发（不进 git 对象库）。

## 本地已带 zip 时一行安装

```sh
cd latest
PACKAGES_DIR="$PWD" ./install.sh "$HOME/.local/pdfa" --with-optional
export PATH="$HOME/.local/pdfa/bin:$PATH"
```
只需核心时去掉 `--with-optional`。`install.sh` 默认从自身所在目录读包，因此也可直接 `./install.sh <前缀>`。

## 一行调用：`kit`

```sh
kit                           # 看全部能力代码
kit report.pdf                # 直接给文件 → 速览（结构 + PDF/A 合规）
kit check report.pdf          # 动词，等同 C1
kit md report.pdf -o a.md     # 几何 markdown，统一 -o
kit convert report.pdf        # 默认 -f 2b，派生 report.pdfa.pdf
kit fix report.pdf            # 组合流程：转换 + 复验
kit meta report.pdf           # 元数据（ExifTool）
kit cross report.pdf          # 双后端交叉核对
kit doctor                    # 体检：就绪 / 缺哪些可选包
kit --json check report.pdf   # 统一 JSON 回执，供 AI 或脚本解析
kit list --json               # 机器可读能力目录
```
`kit` 走子进程 IPC 白名单调用上游工具，不过 shell、无命令注入；`catalog.json` 内嵌进 `pdfatool`，`pkg`/`group` 与包分类严格一致。工具箱本身不含任何 AI 模型或推理运行时。

## 包矩阵（v1.4.0，按功能划分）

| 包 | 类别 | 压缩体积 | 功能定位与内容 |
|---|---|---|---|
| `00-pdf-core.zip` | 必装 1/2 | 91 MB | **PDF 全链路核心**：Ghostscript + `srgb.icc` + `PDFA_def.ps` + veraPDF 1.30.4 + JRE21 + qpdf + `pdfatool` + Zig `pdfx` + `libpdfium.so` + `kit` |
| `01-doc-convert.zip` | 必装 2/2 | 53 MB | **文档转换与排版**：Pandoc 3.15 + Typst |
| `02-meta-optional.zip` | 可选 1/3 | 12 MB | **元数据**：ExifTool 13.68 + PDFBox 3.0.8 + bundled perl |
| `03-image-optional.zip` | 可选 2/3 | 3.2 MB | **图像优化**：MozJPEG + oxipng |
| `04-utils-optional.zip` | 可选 3/3 | 13 MB | **通用辅助与构建**：7-Zip + jq + cmake 4.5.1 + ninja 1.13.2 |

5 个 zip 合计 **172.6 MiB**；实测净安装（剔除解包暂存）核心-only **374.5 MB**、全量 **445.6 MB**。核心-only 覆盖全部 PDF/文档能力（含 Typst），只缺元数据、图像优化与通用辅助。自写代码（Zig + Go）合计 **3.7 MB**，较 v1.3.3 减少 78%。

## 校验

```sh
cd latest && sha256sum -c SHA256SUMS.txt
```
`manifest.json` 同时给出每个包的字节数、SHA-256、条目数、必装标记与零 AI 闸门说明。

## 仓库布局

```
pdfa-offline-kit-repo/
├── README.md                  # 本文件，总入口
├── CHANGELOG.md               # v1.0.5 → v1.4.0 演进与体积对比
├── 发布总览.html              # 离线单页看板（版本线 / 包矩阵 / 命令速查）
├── latest -> releases/v1.4.0  # 当前正式版指针
├── releases/
│   ├── v1.4.0/                # 5 zip + install.sh + manifest.json + SHA256SUMS.txt
│   └── archive/
│       ├── v1.3.1..v1.3.5/    # 历史发行版，仅供追溯，不建议再用
│       └── legacy/            # 早期散装大包（v1.0.5 / 2026.12 单体包）
├── reports/                   # 各版本变更与验证报告
└── reference/kit-prototype/   # kit 中央管理器原型
```

旧路径 `/workspace/pdfa-offline-kit-v1.3.1` ～ `v1.4.0` 均保留为指向本仓库的符号链接，既有引用不会失效。

## 零 AI / 零 Python 底线

不含 `onnxruntime`、`Docling`、`pymupdf4llm/layout`、模型权重，不联网下载缓存。`install.sh` 与各包 `tests/test_light.sh` 均设闸门：包内不得出现 `*.whl` / `*.py` / `*.onnx`，安装前缀不得出现 `py312` / `onnxruntime`。markdown 由字号与行宽的几何规则生成，不调模型、不猜表格。上游二进制保持原样（Java/Perl/Haskell/C/C++/Rust），仅自写胶水层为 Zig + Go。
