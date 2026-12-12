# PDF/A Offline Kit · 三个离线包

**三个离线包，把一台干净的 Linux x86_64 变成能干活的 PDF 工作站。**

不联网、不 `apt`、不 `pip install` 从外网拉包。下载解压，跑一条 `install.sh`，就能做：

- 判断一份 PDF 是不是 **PDF/A**，不合规时指出违反了 **ISO 19005 的哪几条**
- 把普通 PDF **转成 PDF/A**（1b / 2b / 3b），转完自动复验
- 拆解 PDF 内部结构：字体有没有嵌入、有没有 OutputIntent、XMP 写了什么
- 渲染、抽文本、合并拆分、改元数据

底层是 **veraPDF 1.30.4**（PDF/A 官方参考校验器）+ **Ghostscript** + **qpdf 12.4.3** + **PyMuPDF / pikepdf**。

> **本仓库是独立的，与 `PDF-Toolchain`（DeepSeek Harness 插件用）没有任何关系**：不共享代码、不共享发行版、不互相依赖。那边是插件运行时，这边是 PDF/A 归档工具链，装在不同前缀下，互不覆盖。

---

## 三个包

按依赖顺序装。每个包都能独立自检，装完立刻知道好没好。

| # | 包 | 内容 | 体积 | SHA256 |
|---|---|---|---|---|
| 01 | `01-python-runtime.zip` | CPython 3.12.16 + pip 工具链 | 60 MB | `dffe1ca2…24cc` |
| 02 | `02-pdf-libs.zip` | 26 个 PDF 相关 wheel（PyMuPDF / pikepdf / pypdf / pdfminer / fonttools …） | 152 MB | `432100c2…a538d` |
| 03 | `03-pdfa-engine.zip` | veraPDF 1.30.4 + 裁剪 JRE 21 + qpdf + `pdfa` 命令 | 102 MB | `69788ff4…5de366` |

完整校验和见 [`manifest.json`](manifest.json)。

**为什么拆三个？** 单个包 542MB 下载慢、失败要重来、想只用其中一部分也不方便。拆开后每个都在 200MB 以下，01 坏了不影响重下 03。

---

## 快速开始

```bash
# 下载三个包（或从 Releases 页面手动下）
for p in 01-python-runtime 02-pdf-libs 03-pdfa-engine; do
  curl -LO https://github.com/haogepan1-netizen/pdfa-offline-kit/releases/latest/download/$p.zip
done

# 依次装（需要 root；不想用 root 见下文）
for p in 01-python-runtime 02-pdf-libs 03-pdfa-engine; do
  unzip -q $p.zip && (cd $p && sudo ./install.sh)
done

# 试一下
pdfa check 你的文件.pdf
```

装到用户目录、不需要 root：

```bash
BINDIR=$HOME/bin ./install.sh $HOME/.local
```

**唯一需要手动补的系统依赖**是 Ghostscript——校验不需要它，**转 PDF/A 需要**：

```bash
apt install -y ghostscript      # Debian / Ubuntu
dnf install -y ghostscript      # RHEL / Fedora
```

`03` 的安装脚本会检测并明确提示，不会静默失败。

---

## 每个包在干什么

### 01 · Python 运行时

独立 CPython 3.12，不碰系统 Python。装完得到 `python3.12` 和 `pip3.12`。

自检 9 项：版本、解释器路径、标准库（json/sqlite3/ssl/zlib/hashlib/xml/urllib）、site-packages 可写、pip 可用、TLS ≥1.2、gzip 往返。

### 02 · PDF Python 库

26 个预编译 wheel。自检 12 项，**真跑一遍链路**：造 PDF → 渲染成 PNG → 抽文本 → pikepdf 改元数据 → pypdf 读页数 → pdfminer 独立抽一遍 → fonttools 列字体。

四个最容易漏的硬依赖已经带上：`numpy`、`networkx`、`onnxruntime`、`pyyaml`。PyMuPDF 2.2 缺任何一个，`pip install` 会直接中断——很多"精简包"就死在这一步。

### 03 · PDF/A 引擎

veraPDF + 裁剪过的 JRE（`jlink` 从 347MB 压到 60MB）+ qpdf + `pdfa` 命令。

自检**双向验证**：拿内置的不合规 PDF 判 `FAIL`，再用 Ghostscript 转成 PDF/A-2b 判 `PASS`。只会判失败不算通，两个方向都对才算。

```bash
pdfa check  文件.pdf                 # 校验，自动识别等级
pdfa check  目录/ 或 打包.zip         # 批量
pdfa check  文件.pdf -f 2b           # 指定等级
pdfa info   文件.pdf                 # 结构体检（需要 02）
pdfa convert 输入.pdf 输出.pdf -f 2b  # 转换 + 自动复验
```

---

## 读懂校验结果

```
❌ FAIL  1b  /path/a.pdf
        失败规则 3 条: 6.3.4-1, 6.2.3.3-3, 6.7.2-1
```

规则号就是 **ISO 19005 的条款号**：

| 前缀 | 章节 | 常见原因 |
|---|---|---|
| 6.1.x | 文件结构 | 加密、交叉引用损坏 |
| 6.2.x | 图形与色彩 | 缺 OutputIntent、色彩空间未标注 |
| 6.3.x | 字体 | **字体未嵌入**（最常见） |
| 6.7.x | 元数据 | 缺 XMP、`pdfaid:part` 与实际等级不符 |

不要逐条手工修——字体嵌入、色彩空间这类问题手工改几乎不可能。正确做法是 `pdfa convert` 重排一遍，再复验。

---

## 三个坑（都踩过）

1. **等级不通用。** PDF/A-2b 的文件用 `-f 1b` 校验必然 FAIL——2b 基于 PDF 1.7，1b 要求 PDF 1.4。报 FAIL 前先确认要的是哪个等级。

2. **Ghostscript 必须带 `--permit-file-read=<ICC 绝对路径>`。** 少了它，gs 会**静默降级**成普通 PDF，日志里只留一句 `PDF/A processing aborted`，很容易误判成成功。`pdfa.py` 里已经写死。

3. **转换不是无损。** gs 会重排字体、压平透明度，视觉细节可能变。批量转换务必输出到新目录，别覆盖原件。

---

## 系统要求

- **Linux x86_64**（其他平台需替换运行时和 wheel，本仓库不提供）
- glibc ≥ 2.28（Ubuntu 20.04+ / Debian 11+ / RHEL 8+ 都满足）
- 磁盘：三个包合计约 315MB，装完约占 730MB
- Ghostscript（仅转换功能需要）

## 仓库结构

```
.
├── README.md
├── manifest.json                 机器可读的包清单（含 sha256）
├── THIRD-PARTY-NOTICES.md        第三方组件许可
├── LICENSE
└── packages/
    ├── 01-python-runtime/        install.sh / test_python_runtime.py / README
    ├── 02-pdf-libs/              install.sh / test_pdf_libs.py / requirements.txt / README
    └── 03-pdfa-engine/           install.sh / test_pdfa_engine.py / scripts/pdfa.py / README
```

仓库里只有脚本和说明，**二进制都在 [Releases](../../releases)**。想改脚本、想自己打包，改完跑一遍 `packages/*/test_*.py` 就能验证。

## 许可

本仓库的脚本用 MIT。打包的第三方组件各有各的许可（veraPDF 是 GPLv3/MPLv2，JRE 是 GPLv2+CE，PyMuPDF 是 AGPL-3.0，qpdf 是 Apache-2.0），**商用分发前请阅读 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)**。
