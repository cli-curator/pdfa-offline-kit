# 03 · PDF/A 引擎

判断一份 PDF 是不是 **PDF/A**、违反了哪几条标准、能不能转成归档格式——靠的就是这个包。

里面是 **veraPDF 1.30.4**（PDF/A 官方参考校验器）+ 裁剪过的 **JRE 21** + **qpdf 12.4.3** + `pdfa` 命令。

三件套的第三件。依赖 01 的 Python（跑 `pdfa` 命令），建议同时装 02（做结构体检用）。

## 装

```bash
unzip 03-pdfa-engine.zip && cd 03-pdfa-engine
sudo ./install.sh
```

装完自动跑自检：**拿一个内置的不合规 PDF 判 FAIL，再用 Ghostscript 转成 PDF/A-2b 判 PASS**。两个方向都验，才算真通。

## 目录

```
03-pdfa-engine/
├── install.sh
├── test_pdfa_engine.py         自检（内嵌 843 字节测试 PDF，无外部依赖）
├── runtimes/
│   ├── jre-21-vera/            裁剪 JRE（60MB，原 JDK 347MB）
│   ├── verapdf-1.30.4-linux/   已安装目录，拷贝即用
│   ├── qpdf-12.4.3-bin-linux-x86_64.zip
│   └── verapdf-installer.zip   官方安装器（备用，需交互）
└── scripts/
    ├── pdfa.py                 校验 / 体检 / 转换
    └── PDFA_def.ps             Ghostscript 的 PDF/A 定义文件
```

## 为什么 JRE 是裁剪的

原包给的是完整 JDK，347MB。veraPDF 用不到编译器、调试器、文档、源码，`jlink` 裁完只剩 **60MB**，功能完全一样（自检里就是拿它跑的）。

裁掉的模块：`jdk.compiler`、`jdk.javadoc`、`jdk.jshell`、`jdk.zipfs` 等。保留的：`java.base`、`java.desktop`（字体渲染要用）、`java.xml`、`java.logging`、`java.naming`、`java.management`、`java.scripting`、`java.sql`、`jdk.unsupported`。

## 用法

```bash
pdfa check  文件.pdf                 # 校验，自动识别等级
pdfa check  目录/ 或 打包.zip         # 批量
pdfa check  文件.pdf -f 2b           # 指定等级
pdfa info   文件.pdf                 # 结构体检（需要 02）
pdfa convert 输入.pdf 输出.pdf -f 2b  # 转换 + 自动复验
```

输出：

```
❌ FAIL  1b  /path/a.pdf
        失败规则 3 条: 6.3.4-1, 6.2.3.3-3, 6.7.2-1
✅ PASS  2b  /path/b.pdf

共 2 个文件：PASS 1 / FAIL 1
```

规则号 = **ISO 19005 条款号**：

| 前缀 | 章节 | 常见原因 |
|---|---|---|
| 6.1.x | 文件结构 | 加密、交叉引用损坏 |
| 6.2.x | 图形与色彩 | 缺 OutputIntent、色彩空间未标注 |
| 6.3.x | 字体 | 字体未嵌入（最常见） |
| 6.7.x | 元数据 | 缺 XMP、`pdfaid:part` 与等级不符 |

## 三个坑

1. **等级不通用。** PDF/A-2b 的文件用 `-f 1b` 校验必然 FAIL——2b 基于 PDF 1.7，1b 要求 PDF 1.4。报 FAIL 前先确认要哪个等级。
2. **Ghostscript 必须带 `--permit-file-read=<ICC 绝对路径>`。** 少了它，gs 会静默降级成普通 PDF，日志只留一句 `PDF/A processing aborted`，极易当成成功。`pdfa.py` 里已写死。
3. **转换不是无损。** gs 会重排字体、压平透明度。批量转换务必输出到新目录，别覆盖原件。

## 平台要求

仅 **Linux x86_64 的普通发行版**（glibc ≥ 2.28）。包内是 x86_64 + glibc 动态链接的 veraPDF 与 JRE：

- **安卓 / Termux 不行**：bionic libc，JRE 起不来
- **Alpine / musl 不行**：libc 不兼容
- **distroless / scratch 精简容器不行**：没有 shell、没有 glibc 工具链
- **ARM / arm64 不行**：架构不匹配

## 系统依赖

**Ghostscript 不打包**（AGPL，且各发行版都有自己的构建）。校验不需要它，**转换需要**：

```bash
apt install -y ghostscript      # Debian / Ubuntu
dnf install -y ghostscript      # RHEL / Fedora
```

`install.sh` 会检测：找不到会明确提示，自检里对应项标记为「跳过」，不会假装成功。

## 许可

veraPDF 是 **GPLv3 / MPLv2 双许可**，JRE 是 **GPLv2+CE**，qpdf 是 **Apache-2.0**。商用分发前请阅读仓库根目录的 `THIRD-PARTY-NOTICES.md`。
