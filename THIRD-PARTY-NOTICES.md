# 第三方组件许可声明

> ## 先说清楚：本仓库不包含自研软件
>
> 三个离线包里的**全部二进制和库**都是上游项目的原样文件。我们写的只有 977 行安装脚本、自检脚本和 `pdfa.py` 胶水层。
>
> 每个上游文件的 SHA256 都与官方发布核对过：

| 组件 | 版本 | 核对方式 | 结果 |
|---|---|---|---|
| CPython | 3.12.16 | python-build-standalone `20261210/SHA256SUMS` | ✅ 一致 |
| 26 个 wheel | 见 `requirements.txt` | PyPI 官方 digest 逐个比对 | ✅ 26/26 一致 |
| qpdf | 12.4.3 | GitHub `qpdf/qpdf` v12.4.3 同名资产 | ✅ 一致 |
| veraPDF | 1.30.4 | `software.verapdf.org/rel/verapdf-installer.zip` | ✅ 一致 |
| **JRE** | 21.0.13.1 | **我们用 `jlink` 从 Temurin JDK 21 裁剪** | ⚠️ 派生物 |

**JRE 那一行要注意**：它不是上游原样文件，也不是我们的软件，是"用上游工具处理上游产物"得到的派生文件。上游 Temurin JDK 是 347 MB，`jlink` 裁掉编译器、调试器、文档、源码后剩 60 MB。GPLv2+CE 的约束随派生关系一起继承，分发时同样需要提供对应源码（Temurin 官方源即可）。

---

本仓库（`packages/` 下的脚本、`pdfa.py`）使用 **MIT** 许可。
但三个离线包里打包的第三方组件各有各的许可，**分发或商用前请逐项确认**。

## 运行时

| 组件 | 版本 | 许可 | 说明 |
|---|---|---|---|
| CPython | 3.12.16 | PSF License 2.0 | 可自由分发，保留版权声明 |
| OpenJDK (Temurin) | 21.0.13.1 | GPLv2 + Classpath Exception | 通过 `jlink` 裁剪，裁剪产物同样受 GPLv2+CE 约束 |
| Node.js | 24.24.0 / 26.15.0 | MIT | 本仓库的安装脚本不使用，仅原样保留 |

## PDF 引擎

| 组件 | 版本 | 许可 | 说明 |
|---|---|---|---|
| **veraPDF** | 1.30.4 | **GPLv3 / MPLv2 双许可** | 可选择其一遵守。GPLv3 要求分发时提供对应源码 |
| **qpdf** | 12.4.3 | Apache-2.0 | 需保留 NOTICE 与许可文本 |
| MuPDF（源码） | 1.28.6 | AGPL-3.0 | 仅源码备查，未编译进任何包 |

## Python 库

| 组件 | 版本 | 许可 |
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
| 其余传递依赖 | — | 均为 MIT / BSD / Apache-2.0 类宽松许可 |

## 可选包 06 组件

| 组件 | 许可 | 说明 |
|---|---|---|
| Typst 0.15.1 | Apache-2.0 | 官方二进制原样打包 |
| Pandoc 3.15 | GPL-2.0-or-later | 官方二进制原样打包 |
| Ghostscript 10.08.1 | **AGPL-3.0** | 官方 snap payload 重打包，免 snapd；也可改用系统包管理器安装 |

## 重点提醒

**PyMuPDF 是 AGPL-3.0。** 如果你的产品通过网络向第三方提供服务并使用 PyMuPDF，AGPL 可能要求你公开整个服务的源码。商业闭源场景请购买 Artifex 的商业许可，或改用 `pypdf` + `pdfminer.six`（BSD/MIT）组合——它们在同一批 wheel 里，够用的话可以避开 AGPL。

**veraPDF 是 GPLv3/MPLv2 双许可。** 选 MPLv2 可以只公开 veraPDF 自身的修改，不波及你的代码，通常是更省事的选择。

**Ghostscript 是 AGPL-3.0。** 只做校验不需要它；一旦用了 `pdfa convert`，就要考虑 AGPL 的约束。

以上仅为许可信息汇总，不构成法律意见。正式分发前请咨询法务或逐项阅读上游许可原文。

---

## 怎么自己复核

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

# 26 个 wheel：对照 PyPI 每个包的 JSON 里的 digests.sha256
curl -fsSL https://pypi.org/pypi/pikepdf/json | python3 -c \
  "import sys,json;[print(i['filename'],i['digests']['sha256']) for i in json.load(sys.stdin)['urls']]"
```

四条都能对上，说明你手上的文件和官方发布的是同一份。
