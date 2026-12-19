# PDF/A Offline Kit · 三个离线包

**中文** · [English](README.en.md)

**三个离线包，把一台干净的 Linux x86_64 变成能干活的 PDF 工作站。** 不联网、不 `apt`、不 `pip install`，下载解压、一条 `install.sh` 装完，`pdfa check` 一条命令给结论：

![pdfa check 判 FAIL → 转 PDF/A-2b → 复验 PASS（真实输出）](docs/demo.png)

> **适用平台：x86_64 的普通 Linux 发行版**（Ubuntu / Debian / RHEL / CentOS / Fedora / openSUSE，glibc ≥ 2.28，有完整 shell 与 unzip/tar）。
> **不适用于：安卓 / Termux、Alpine 等 musl 系统、distroless 等精简容器、ARM / arm64、macOS、Windows。** 详见 [平台要求](#平台要求重要)。
>
> **AI 平台能不能用**（纯聊天的 AI、纯调试 API 的平台、不支持上传文件的平台、纯办公的 AI——这四类都跑不了，原因不同）见 [`docs/PLATFORMS.md`](docs/PLATFORMS.md)。

> ⚠️ **非自研。** 这里的引擎没有一个是我们写的——veraPDF 是 veraPDF 联盟的，qpdf 是 Jay Berkenbilt 的，CPython 是 Python 软件基金会的，30 个 Python 库各有作者。我们做的是**收集、核对来源、打包、写一层能用的外壳**。
>
> 原创部分一共 **1,680 行**（三个必装包 1,319 行 + 可选 04 包 161 行 + 可选 05 包 148 行 + 可选 06 包 52 行），逐项列在 [这不是我们写的](#这不是我们写的)。

不联网、不 `apt`、不 `pip install` 从外网拉包。下载解压，跑一条 `install.sh`，就能做：

- 判断一份 PDF 是不是 **PDF/A**，不合规时指出违反了 **ISO 19005 的哪几条**
- 把普通 PDF **转成 PDF/A**（1b / 2b / 3b），转完自动复验
- 拆解 PDF 内部结构：字体有没有嵌入、有没有 OutputIntent、XMP 写了什么
- 渲染、抽文本、合并拆分、改元数据

底层是 **veraPDF 1.30.4**（PDF/A 官方参考校验器）+ **Ghostscript** + **qpdf 12.4.3** + **PyMuPDF / pikepdf**。

> **本仓库是独立的，与 `PDF-Toolchain`（DeepSeek Harness 插件用）没有任何关系**：不共享代码、不共享发行版、不互相依赖。那边是插件运行时，这边是 PDF/A 归档工具链，装在不同前缀下，互不覆盖。

---

## 三个必装包 + 三个可选包

按依赖顺序装。每个包都能独立自检，装完立刻知道好没好。前三个必装；`04`（加密 / 国密）、`05`（PDF 图片工具链）和 `06`（文档工具）是可选包，只做 PDF/A 检查与转换的话都不用装。

| # | 包 | 内容 | 体积 | SHA256 |
|---|---|---|---|---|
| 01 | `01-python-runtime.zip` | CPython 3.12.16 + pip 工具链 | 59 MB | `fa156bb1…ef442` |
| 02 | `02-pdf-libs.zip` | 26 个 PDF 相关 wheel（PyMuPDF / pikepdf / pypdf / pdfminer / fonttools …） | 151 MB | `4f0734bc…38de00` |
| 03 | `03-pdfa-engine.zip` | veraPDF 1.30.4 + 裁剪 JRE 21 + qpdf + `pdfa` 命令 | 100 MB | `a17db5f6…250147` |
| 04 | `04-optional-crypto.zip` | **可选**：6 个 wheel（pynacl / zstandard / gmssl / pycryptodomex / cffi / pycparser）—— 加密、签名、国密 SM2/SM3/SM4 | 9 MB | `af213619…3c81c9` |
| 05 | `05-pdf-image.zip` | **可选**：PDF 图片处理工具链 —— pyvips + 预编译 libvips 8.18.8（含 MozJPEG）+ ExifTool 13.68 + 8 个源码包 | 93 MB | `31696314…9e472` |
| 06 | `06-doc-tools.zip` | **可选**：文档工具 —— Typst 0.15.1 + Pandoc 3.15 + Ghostscript 10.08.1，免系统包管理器 | 70 MB | `e6f75961…ae3c` |

> **不想分四次下？** 还有单包版 `pdfa-offline-kit-standalone-1.2.0.zip`（320 MB）：01–04 四个包合成一个，解压后一条 `./install.sh` 装完三个必装包（`04` 默认不装，需要时加 `WITH_CRYPTO=1`）；分开发的 `install-all.sh` 只装 01/02/03，要用 04 请单独装。`05`、`06` 不在单包里，单独下。日常升级仍只需替换 03 包，不必重下这 320 MB。

完整校验和见 [`manifest.json`](manifest.json)。

**为什么拆三个？** 单个包 320MB 下载慢、失败要重来、想只用其中一部分也不方便。拆开后每个都在 200MB 以下，01 坏了不影响重下 03。

---

## 快速开始

**方式一：一键装完（推荐）**

```bash
curl -fsSLO https://raw.githubusercontent.com/cli-curator/pdfa-offline-kit/main/install-all.sh
sudo sh install-all.sh                 # 装到 /opt/pdfa-kit，命令进 /usr/local/bin
# 免 root： sh install-all.sh $HOME/.local      → 命令进 $HOME/.local/bin
```

脚本先检查平台（Linux / x86_64 / glibc ≥ 2.28，非安卓、非 musl），再依次下载三个必装包、**用 `SHA256SUMS.txt` 比对校验和**、逐个安装并跑自检，任何一步失败立即停，不留半残环境。三个 zip 已在当前目录时优先用本地的，可离线安装（自改过的包用 `SKIP_VERIFY=1` 跳过校验）。

**方式二：手动装三个必装包**

```bash
for p in 01-python-runtime 02-pdf-libs 03-pdfa-engine; do
  curl -LO https://github.com/cli-curator/pdfa-offline-kit/releases/latest/download/$p.zip
  unzip -q $p.zip && (cd $p && sudo ./install.sh)
done
```

需要加密或国密（SM2/SM3/SM4）时，再单独装可选包：

```bash
curl -LO https://github.com/cli-curator/pdfa-offline-kit/releases/latest/download/04-optional-crypto.zip
unzip -q 04-optional-crypto.zip && (cd 04-optional-crypto && sudo ./install.sh)
```

**试一下**

```bash
pdfa check 你的文件.pdf
```

装到用户目录、不需要 root：

```bash
BINDIR=$HOME/bin ./install.sh $HOME/.local
```

Ghostscript 校验不需要、**转 PDF/A 需要**；装可选包 `06-doc-tools` 即带 Ghostscript 10.08.1，免系统包管理器。也可以用系统包：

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

### 04 · 可选加密与压缩库

**只有需要对文件做加密、签名或国密算法（SM2/SM3/SM4）处理时才装；只做 PDF/A 检查与转换可以跳过。**

6 个 wheel：`pynacl`、`zstandard`、`gmssl`、`pycryptodomex`（gmssl 的硬依赖）+ `cffi`、`pycparser`。自检 6 项，同样实跑：Ed25519 签名验签、SecretBox 往返、zstd 压缩往返、SM3 标准向量、SM4 ECB/CBC 往返、SM2 签名验签（含篡改拒绝）。

装它不影响 01/02/03 的任何行为；不装它，`pdfa check` / `pdfa convert` 完全正常。

### 05 · PDF 图片处理工具链

**给"把 PDF 里的图片抽出来重压、读 EXIF、转色彩空间"的场景用；只做 PDF/A 检查与转换可以跳过。**

pyvips 3.2.0 + 预编译 libvips 8.18.8（内含 MozJPEG）、ExifTool 13.68（纯 Perl 脚本，解包即用），外加 libvips 8.19.0 / MozJPEG 4.1.5 / lcms2 2.17 / libwebp 1.5.0 / libtiff 4.7.0 / libexif 0.6.25 / libxml2 2.14.6 / nasm 2.16.03 八个源码包（要自己编 trellis、sharp_yuv 时用）。

自检 6 项实跑：导入与版本、JPEG 往返、MozJPEG trellis 生效（540 B → 345 B）、JPEG/PNG/WebP/TIFF 四种写出、`exiftool -ver`、源码包齐全。需要系统里有 `perl`；`sharp_yuv` 在 8.18.8 预编译里没有，要用得自己编 8.19.0——README 写清楚了，不冒充。

装它不影响 01/02/03/04 的任何行为。


### 06 · 文档工具

**排版、格式转换或转 PDF/A 时装；只做 PDF/A 检查可以跳过。** Typst 0.15.1 + Pandoc 3.15 + Ghostscript 10.08.1，官方二进制校验后打包，免系统包管理器、免 root（装到用户前缀）。自检实跑三件版本与转换。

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

## 外部压测（四轮，都修了）

2026 年 12 月，一个外部 AI 智能体（Meta 的 Muse）自己找到这个仓库，下载三个必装包、在云端虚拟机上跑起来，连续提了三份缺陷报告。之后在实际安装中又暴露一处依赖缺失，一并修了。四处都复现、都修了：

| # | 症状 | 根因 | 修在哪 |
|---|---|---|---|
| MUSE-001 | 合规的 PDF/A-4f 被判 ERROR；Type0 字体误报"未嵌入" | 等级白名单缺 `ua1`/`ua2`；字体检查没沿 `DescendantFonts` 归属查找 | v1.0.2 |
| MUSE-002 | 一份 PDF 有多个字体，`pdfa info` 只报 1 个 | `id(obj.objgen)` 作键，临时 tuple 地址被复用；直接对象 `objgen` 恒为 `(0,0)` | v1.0.3 |
| MUSE-003 | 大文件校验 OOM，进程被杀且看不到原因 | JVM 默认堆过小；解析层 `OOM`/`Exception`/`Error` 行被 `WARNING` 规则吞掉 | v1.0.4 |
| MUSE-004 | 装完 02 后 `import nacl` / `import zstandard` 直接 ModuleNotFoundError | 02 的依赖清单缺 `pynacl`/`zstandard`；且 `install.sh` 第三条解释器查找会命中 Ubuntu 24.04 自带的 Python 3.12.3，wheel 装进了系统环境 | v1.0.5 |

每条修复在自检脚本里都有对应断言（`test_pdfa_engine.py` 11 项、`test_pdf_libs.py` 12 项，全过）；逐条记录见 [Releases](https://github.com/cli-curator/pdfa-offline-kit/releases)。

---

## 平台要求（重要）

**这是给普通 Linux 服务器 / 桌面用的，不是给手机用的。**

分两层看：**操作系统**能不能装（下表），**运行它的 AI 平台**有没有执行能力（见 [`docs/PLATFORMS.md`](docs/PLATFORMS.md)）。两层都过才装得上。

| | 要求 |
|---|---|
| **架构** | `x86_64`（amd64）。ARM / arm64 / Apple Silicon 不适用 |
| **系统** | 标准 Linux 发行版：Ubuntu 20.04+ / Debian 11+ / RHEL 8+ / CentOS Stream / Fedora / openSUSE |
| **C 库** | **glibc ≥ 2.28**（Ubuntu 22.04 是 2.35，RHEL 8 是 2.28，都满足） |
| **基础工具** | `sh`、`unzip`、`tar`、`curl` 或 `wget`（`install-all.sh` 会检查） |
| **权限** | 装到 `/opt` 需要 root；装用户目录不需要 |
| **磁盘** | 三个必装包合计约 311 MB（另可选 04 约 8.9 MB、05 约 93 MB），装完约 730 MB |
| **Ghostscript** | 仅 `pdfa convert` 需要（`apt install -y ghostscript`），校验不需要 |

### 明确不支持

| 环境 | 为什么不行 |
|---|---|
| **安卓 / Termux** | 安卓用 bionic libc，不是 glibc。包里是 x86_64 + glibc 动态链接的预编译二进制，ABI 不兼容，`GLIBC_x.xx not found` 或直接 `Exec format error`。手机上请只上传 PDF，计算放桌面机 |
| **Alpine / musl** | musl libc 与 glibc 二进制不兼容，需另建 gcompat 环境或换发行版 |
| **distroless / scratch / 精简容器** | 没有 shell、没有 `unzip`/`tar`、没有 glibc 工具链，`install.sh` 无法执行 |
| **WSL1** | 内核兼容层不支持部分 syscall，JRE 会崩；WSL2 可以 |
| **macOS / Windows** | 二进制是 Linux ELF，且脚本用 `uname`/`/proc` 判断平台 |

`install-all.sh` 启动时会依次检查 **Linux → x86_64 → 非安卓 → 非 musl → glibc ≥ 2.28**，任一项不满足立即报错退出，不会装到一半留下半残环境。单个 `install.sh` 只检查 Linux + x86_64，所以**建议用 `install-all.sh`**。

## 仓库结构

```
.
├── install-all.sh                一键装完三个必装包（含平台检查与 sha256 校验）
├── SHA256SUMS.txt                五个包（含可选 04 / 05）的校验和（sha256sum -c 可直接用）
├── README.md
├── manifest.json                 机器可读的包清单（含 sha256）
├── scripts/check-release.sh      发版自检：latest 是否自带六个包、哈希是否与 SHA256SUMS 一致
├── THIRD-PARTY-NOTICES.md        第三方组件许可
├── LICENSE
├── docs/
│   └── PLATFORMS.md              支持/不支持的环境（操作系统 + AI 平台能力）
└── packages/
    ├── 01-python-runtime/        install.sh / test_python_runtime.py / README
    ├── 02-pdf-libs/              install.sh / test_pdf_libs.py / requirements.txt / README
    ├── 03-pdfa-engine/           install.sh / test_pdfa_engine.py / scripts/pdfa.py / README
    ├── 04-optional-crypto/       install.sh / test_optional_crypto.py / requirements.txt / README（可选）
    ├── 05-pdf-image/             install.sh / test_pdf_image.py / requirements.txt / README（可选）
    └── 06-doc-tools/             install.sh / test_doc_tools.py / README（可选）
```

仓库里只有脚本和说明，**二进制都在 [Releases](../../releases)**。想改脚本、想自己打包，改完跑一遍 `packages/*/test_*.py` 就能验证。

## 这不是我们写的

**三个必装包和三个可选包里没有一样自研软件。** 全部是上游项目的原样文件，我们只加了一层安装脚本和命令包装。

### 上游文件核对（逐个比对过官方值）

| 组件 | 版本 | 文件 | 核对方式 | 结果 |
|---|---|---|---|---|
| **CPython** | 3.12.16 | `cpython-3.12.16+20261210-x86_64-unknown-linux-gnu-install_only.tar.gz` | 对照 python-build-standalone `20261210/SHA256SUMS` | ✅ 一致 |
| **26 个 wheel** | 见 `requirements.txt` | `*.whl` | 逐个对照 PyPI 官方 digest | ✅ 26/26 一致 |
| **qpdf** | 12.4.3 | `qpdf-12.4.3-bin-linux-x86_64.zip` | 对照 GitHub `qpdf/qpdf` v12.4.3 同名资产 | ✅ 一致 |
| **veraPDF** | 1.30.4 | `verapdf-installer.zip` | 对照 `software.verapdf.org/rel/verapdf-installer.zip` | ✅ 一致 |
| **JRE** | 21.0.13.1 | `jre-21-vera/` | 我们用 `jlink` 从 Temurin JDK 21 裁剪 | ⚠️ **派生物，非上游原件** |

最后一行要特别说明：**这个 JRE 是我们自己裁的**。上游 Temurin JDK 347MB，用 `jlink` 去掉编译器、调试器、文档、源码，剩 60MB。所以它既不是"上游原样"，也不是"我们写的软件"——是**用上游工具处理上游产物**得到的派生文件。

### 我们写的部分（1,680 行，就这些）

| 文件 | 行数 | 干什么 |
|---|---|---|
| `install-all.sh` | 205 | 一键装三个必装包，含平台闸门与 sha256 校验 |
| `packages/03-pdfa-engine/scripts/pdfa.py` | 382 | `pdfa check / info / convert` 三个命令的胶水层 |
| `packages/03-pdfa-engine/test_pdfa_engine.py` | 311 | 03 包自检（6 项） |
| `packages/02-pdf-libs/test_pdf_libs.py` | 151 | 02 包自检（12 项） |
| `packages/01-python-runtime/test_python_runtime.py` | 97 | 01 包自检（9 项） |
| `packages/03-pdfa-engine/install.sh` | 90 | 装 veraPDF/JRE/qpdf |
| `packages/01-python-runtime/install.sh` | 44 | 装 CPython |
| `packages/02-pdf-libs/install.sh` | 39 | 装 wheel |
| `packages/04-optional-crypto/install.sh` | 42 | 装加密 wheel（可选包） |
| `packages/04-optional-crypto/test_optional_crypto.py` | 119 | 04 包自检（6 项） |
| `packages/05-pdf-image/install.sh` | 62 | 装图片库 + ExifTool（可选包） |
| `packages/05-pdf-image/test_pdf_image.py` | 86 | 05 包自检（6 项） |
| `packages/06-doc-tools/install.sh` | 34 | 装 Typst/Pandoc/Ghostscript（可选包） |
| `packages/06-doc-tools/test_doc_tools.py` | 18 | 06 包自检 |

前八项属三个必装包，合计 **1,319 行**；04 的两项 **161 行**；05 的两项 **148 行**；06 的两项 **52 行**；总计 **1,680 行**。

另外 `scripts/PDFA_def.ps` **是 Ghostscript 发行版自带的样例文件**，我们只改了一行——把 ICC 配置的路径换成绝对路径。这不算我们的作品。

### 所以这个仓库的价值在哪

不在代码，在**这三件事**：

1. **省掉收集**：veraPDF 的安装器是交互式的、qpdf 的构建要挑平台、26 个 wheel 有依赖闭包、CPython 要独立构建——凑齐这一套要半天
2. **核对来源**：上面那张表，每个文件都能自己复核。网上随便下的整合包给不了这个
3. **跑通闭环**：`FAIL` → 转换 → `PASS` 这条链路，我拿真实文件验过——两份真实大文件（127 页 18.0 MB、158 页 4.4 MB）实测均判 `PASS` PDF/A-3b，约 21 秒 / 12 秒，不是"装上就算完"

一句话：**别人的引擎，加一层能用的外壳。** 外壳也是劳动，但不是发明。

---

## 许可

**MIT 只覆盖我们写的那 1,680 行脚本和文档。** 三个必装包和 04、05、06 里打包的第三方组件各有各的许可，**商用分发前必须逐项确认**，见 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)。

最容易踩的两条：

- **PyMuPDF 是 AGPL-3.0**——如果你把 02 包装进对外提供的服务里，AGPL 会要求你开源整个服务。自用无所谓。
- **veraPDF 是 GPLv3 / MPLv2 双许可**——可以选 MPLv2 避开 GPL 的传染性。

要找"作者"，去上游；这里只有整理者。


## 07-pdfjs-tools.zip（62.6 MB，附件待补）

新增可选包说明：`07-pdfjs-tools.zip`（62.6 MB）为 pdf.js / MozJPEG 工具包。附件待补——本说明先行写入，07 包二进制随后补入 Release 附件；在附件补齐前，Release 附件仍以现有包为准，07 的 SHA256 亦随附件一并补入。
