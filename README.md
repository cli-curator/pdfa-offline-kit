# PDF/A Offline Kit · v1.3.0（00–05 离线包）

**中文** · [English](README.en.md)

**v1.3.0 把离线包重组为 00–05 共六个包（00–04 为核心包，05 为可选包），把一台干净的 Linux x86_64 变成能干活的 PDF 工作站。** 不联网、不 `apt`、不 `pip install`；从 Release 下载附件、核对 SHA256、运行一条 `install.sh` 装完，`pdfa check` 一条命令给结论。

![pdfa check 判 FAIL → 转 PDF/A-2b → 复验 PASS（真实输出）](docs/demo.png)

> **适用平台：x86_64 的普通 Linux 发行版**（Ubuntu / Debian / RHEL / CentOS / Fedora / openSUSE，glibc ≥ 2.28，有完整的 POSIX 用户空间）。
>
> **不适用于：安卓 / Termux、Alpine 等 musl 系统、distroless 等精简容器、ARM / arm64、macOS、Windows。**
>
> ⚠️ **非自研。** 这里的引擎没有一个是我们写的——veraPDF、qpdf、CPython 等组件均为上游原样分发，我们只做离线打包与外壳脚本。逐项出处与许可见 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)，每份许可的原文都在压缩包内的 `licenses/` 目录里。

## v1.3.0 附件（共 9 件）

下载页：[Release v1.3.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0)（Latest）

| 文件 | 大小 | 说明 |
| --- | --- | --- |
| `00-runtime-core.zip` | 78.6 MB | 00 · 运行时核心（核心包） |
| `01-pdfa-engine.zip` | 82.1 MB | 01 · PDF/A 引擎（核心包） |
| `02-doc-data.zip` | 81.3 MB | 02 · 文档数据（核心包） |
| `03-pdfjs-libs.zip` | 80.5 MB | 03 · PDF.js 库（核心包） |
| `04-build-libs.zip` | 79.7 MB | 04 · 构建库（核心包） |
| `05-extract-image-optional.zip` | 179 MB | 05 · 图片提取（可选包，按需下载） |
| `install.sh` | 17.4 KB | 安装脚本 |
| `manifest.json` | 2.68 KB | 附件清单 |
| `SHA256SUMS.txt` | 674 Bytes | SHA256 校验和 |

> 旧版（≤ v1.2.0）的 01–06 分包口径已由 v1.3.0 的 00–05 口径取代；旧包的编号与本版不对应，不要混用不同版本的附件。

## 下载、校验与安装

1. 从 [Release v1.3.0](https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0) 下载核心包 `00`–`04`，以及 `install.sh`、`manifest.json`、`SHA256SUMS.txt`；需要图片提取时再下载可选包 `05`。全部放到同一目录。
2. 安装前核对 SHA256（未下载可选包 05 时用 `--ignore-missing` 跳过缺失项）：

```bash
sha256sum -c --ignore-missing SHA256SUMS.txt
```

3. 运行安装脚本：

```bash
chmod +x install.sh
./install.sh
```

附件清单以随附的 `manifest.json` 为准。

## 用法

```bash
pdfa check 文件.pdf                 # 默认判 PDF/A-2b，输出 PASS/FAIL 结论
pdfa check --flavour 2b 文件.pdf
```

**最常见的坑：字体未嵌入。** 字体未嵌入的 PDF 过不了任何 PDF/A 档位。`pdfa check` 判 FAIL 后请先看报告里的字体项——补齐字体嵌入再复验，不要反复改档位碰运气。

## 平台要求（重要）

- x86_64 架构，glibc ≥ 2.28 的普通 Linux 发行版。
- 不支持安卓 / Termux、musl 系统（如 Alpine）、distroless 等精简容器、ARM / arm64、macOS、Windows。

## 这不是我们写的

veraPDF、qpdf、CPython 等引擎与运行时均为上游项目原样分发，版权归各自作者与组织所有；我们的工作是离线打包、校验与外壳脚本。完整出处、版本与许可见 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)。

**许可提醒：** veraPDF 采用 AGPLv3 / MPLv2 双许可。将其用于商业或闭源场景前，请先评估 AGPL 的传染性义务；本仓库的打包分发不构成法律意见。

## 镜像

- GitHub（附件下载）：https://github.com/cli-curator/pdfa-offline-kit/releases/tag/v1.3.0
- Codeberg（代码与说明镜像）：https://codeberg.org/YUMMRED-PAN/pdfa-offline-kit
