# 02 · PDF Python 库

26 个预编译 wheel，离线装，覆盖 PDF 的**读、改、渲染、抽文本、查字体**。

三件套的第二件。依赖 01 提供的 Python 3.12。

## 装

```bash
unzip 02-pdf-libs.zip && cd 02-pdf-libs
sudo ./install.sh              # 装到 01 的 Python 里
```

脚本会自动找 01 装的解释器（`/opt/py312/...` → `PATH` 里的 `python3.12`），找不到就明确报错，不会往系统 Python 里乱装。

装完自动跑自检：**造一个 PDF、渲染成图、抽文本、改元数据、读页数、查字体**——真的跑一遍链路，不是只 `import`。

## 目录

```
02-pdf-libs/
├── install.sh
├── requirements.txt         直接依赖（分四组标注）
├── test_pdf_libs.py         自检
├── wheels/                  26 个 wheel
└── source/
    └── mupdf-1.28.6.tgz     MuPDF 源码（备查，PyMuPDF 已内置，无需编译）
```

## 都有什么

| 用途 | 库 |
|---|---|
| 渲染 / 文本抽取 / 页面操作 | **PyMuPDF 2.2**（自带 MuPDF） |
| 底层对象操作 | **pikepdf 10.18.3**（自带 libqpdf 12.4.2） |
| 合并 / 拆分 / 旋转 / 元数据 | **pypdf 7.3.1** |
| 文本抽取备选 | **pdfminer.six 20260107** |
| 字体解析（查嵌入状态） | **fonttools 4.69.1** |
| 图像 / XML / RDF | Pillow 13.0.0、lxml 6.2.1、rdflib 7.6.0 |
| 安全解析 / 类型识别 | defusedxml、filetype |

**四个容易漏的硬依赖**：`numpy`、`networkx`、`onnxruntime`、`pyyaml`。PyMuPDF 2.2 缺任何一个，`pip install` 会直接中断。很多"精简包"就是漏在这里，装到一半报 `Could not find a version that satisfies...`。

## 自检做了什么

`python3.12 test_pdf_libs.py` 会跑 12 项：

1. 用 PyMuPDF 造一个带文字和图形的 PDF
2. 渲染成 PNG，检查像素尺寸
3. 抽文本，验证内容对得上
4. 用 pikepdf 改 `/Title` 再读回来
5. 用 pypdf 读页数和页面尺寸
6. 用 pdfminer 独立抽一遍文本
7. 用 fonttools 列出页面字体
8. Pillow 读回渲染图
9. lxml 解析一段 XMP
10. rdflib 解析 RDF
11. onnxruntime 加载
12. filetype 魔数识别

任何一项失败返回非 0，安装脚本会停下。

## 注意

- 仅 **Linux x86_64 的普通发行版**（glibc ≥ 2.28），且必须配 **Python 3.12**（wheel 是 cp312 标签）。**安卓 / Termux、Alpine(musl)、distroless、ARM 都不行**。
- `pymupdf 2.2` 是 **AGPL-3.0** 许可，商用前请确认合规。详见仓库根目录 `THIRD-PARTY-NOTICES.md`。
- 这个包只管"能读写 PDF"。**判断是否合规 PDF/A、把文件转成归档格式**在 03。
