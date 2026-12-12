# 01 · Python 运行时

离线可装的独立 CPython 3.12 环境，**不碰系统 Python**，装完得到 `python3.12` 和 `pip3.12` 两个命令。

这是三件套的第一件。02 的 PDF 库、03 的校验脚本都跑在它上面。

## 装

```bash
unzip 01-python-runtime.zip && cd 01-python-runtime
sudo ./install.sh              # 装到 /opt
# 或装到用户目录，不需要 root：
BINDIR=$HOME/bin ./install.sh $HOME/.local
```

装完自动跑自检，输出 9 项检查结果。全部 ✅ 才算成功。

## 目录

```
01-python-runtime/
├── install.sh                     安装脚本
├── test_python_runtime.py         自检（无第三方依赖，随时可重跑）
├── runtimes/
│   └── cpython-3.12.16 ... .tar.gz
└── wheels/                        pip / setuptools / wheel / packaging / pyparsing / typing_extensions
```

## 装了什么

| 项 | 说明 |
|---|---|
| CPython 3.12.16 | 官方 `install_only` 构建，自带 pip |
| 安装位置 | `<前缀>/py312/python` |
| 命令 | `<命令目录>/python3.12`、`pip3.12` |
| 基础工具 | pip 26.3.1、setuptools 84.2.1、wheel 0.48.0 |

**为什么不带 numpy / pandas 这些？** 它们属于 02 的 PDF 库依赖，分开打包才能让每个包都压在 200MB 以下。01 只保证"有一个干净的 Python 能跑"。

## 自检做了什么

`python3.12 test_python_runtime.py` 会验证：

- 版本是不是 3.12.x
- 解释器路径存在且可执行
- 标准库关键模块（json / sqlite3 / ssl / zlib / hashlib / xml / urllib）能否导入
- site-packages 是否可写（决定后续能不能装 02 的包）
- pip 是否可用
- TLS 是否 ≥ 1.2
- gzip 压缩解压往返是否正常

任何一项失败会返回非 0，`install.sh` 会直接报错停下，不会留个半残环境。

## 注意

- 仅 **Linux x86_64 的普通发行版**（glibc ≥ 2.28）。**安卓 / Termux、Alpine(musl)、distroless 精简容器、ARM 都不行**——这是预编译二进制，ABI 不兼容，不是缺依赖。
- 装到 `/opt` 需要 root；不想用 root 就用 `$HOME/.local` 那种方式，但记得把 `$HOME/bin` 加进 `PATH`。
- 这个包**不装 Ghostscript**。PDF/A 转换需要系统的 `gs`，由 03 检测并提示。
