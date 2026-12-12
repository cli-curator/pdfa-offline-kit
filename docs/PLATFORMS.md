# 支持与不支持的环境

这套包能不能用，要过**两道关**：先看操作系统，再看运行它的 AI / 平台有没有执行能力。

一句话结论：**它只能在「x86_64 的普通 Linux」上、由「能执行 shell 且能拿到文件」的 AI 来跑。** 两条缺一条，都装不上。

---

## 一、操作系统 / 架构

### 支持

| 项 | 要求 |
|---|---|
| 架构 | `x86_64`（amd64） |
| 系统 | Ubuntu 20.04+ / Debian 11+ / RHEL 8+ / CentOS Stream / Fedora / openSUSE，或其他同代 glibc 发行版 |
| C 库 | **glibc ≥ 2.28** |
| 基础工具 | `sh`、`unzip`、`tar`、`sha256sum`、`curl` 或 `wget` |
| 权限 | 装 `/opt` 需 root；装用户目录不需要 |
| 磁盘 | 包 315MB，装完约 730MB |

### 不支持

| 环境 | 卡在哪 | 有没有绕法 |
|---|---|---|
| **安卓 / Termux** | 安卓用 bionic libc，不是 glibc。包内是 x86_64 + glibc 动态链接的预编译二进制，`Exec format error` 或 `GLIBC_x.xx not found` | 没有。手机只负责上传 PDF，计算放桌面机 |
| **Alpine / musl** | musl 与 glibc 二进制 ABI 不兼容 | 换 Debian/Ubuntu 镜像，或在 Alpine 里装 `gcompat` 并自担风险 |
| **distroless / scratch / 精简容器** | 没有 shell、没有 `unzip`/`tar`、没有 glibc 工具链，`install.sh` 根本执行不了 | 用 `ubuntu:22.04` 这类完整镜像 |
| **ARM / arm64 / Apple Silicon** | 架构不匹配 | Docker 加 `--platform linux/amd64` 走 qemu 模拟，**慢且 JRE 偶发崩溃，不保证可用** |
| **WSL1** | syscall 兼容层不完整，JRE 起不来 | 升级到 WSL2 |
| **macOS / Windows** | 二进制是 Linux ELF，脚本靠 `uname`/`/proc` 判断平台 | 用 Docker 或一台 Linux 机器 |

---

## 二、AI / 平台能力

能打开这个网页，不等于能跑这套包。真正的门槛是四条：

1. **能执行 shell 命令** —— 不是只能生成文本，而是能真的 `sh install-all.sh` 并拿到输出
2. **有可写文件系统** —— 至少 1GB，能往 `/opt` 或 `$HOME` 写
3. **能拿到二进制** —— 能 `curl` 下载 315MB，或能接收你上传的 zip
4. **宿主是 x86_64 Linux + glibc** —— 见上一节

### 四类用不了的平台

| 平台类型 | 典型形态 | 卡在哪一条 | 还能帮你做什么 |
|---|---|---|---|
| **纯聊天的 AI** | 网页对话，只能收发文本 | ①②③ 全卡：不能执行命令、没有持久磁盘、拿不到二进制 | 让它读本仓库 README，替你写出安装命令；你把 `pdfa check` 的输出贴回去，它负责解读规则号 |
| **纯调试 API 的平台 AI** | API playground、请求测试台 | ①③：只有单次 HTTP 请求-响应，没有 shell、没有磁盘 | 能帮你检查 release 的 JSON、看资产是否齐全；装不了 |
| **不支持上传文件的平台** | 只有文字输入框 | ③：拿不到 zip，也拿不到你要处理的 PDF | 只能给方案和命令，碰不到你的文件 |
| **纯办公的 AI** | Word / Excel / PPT 助手 | ①：沙箱内只操作文档对象，没有 shell，不能装系统包 | 能抽 PDF 文本、改文档；做不了 ISO 19005 逐条合规判定 |

### 为什么"会聊天"不等于"能跑"

大模型能背出 PDF/A 的条款号，但**判断一份文件到底合不合规，必须逐条跑 veraPDF 的机器校验**——这是确定性计算，不是语言能力。没有 shell 的 AI 只能"猜"，猜出来的 `PASS` 一文不值。

所以这套包的设计是：**AI 负责调用，veraPDF 负责判定。** 前提是那个 AI 真的能调用。

---

## 三、把这段丢给 AI，让它自查

```
请依次执行并原样贴回结果：
uname -s; uname -m; getconf GNU_LIBC_VERSION; command -v unzip tar sha256sum curl wget
```

判定：

- `Linux` + `x86_64` + `glibc 2.28+` → **可以装**，继续 `install-all.sh`
- 报 `command not found`、或 `uname` 输出 `Darwin`/`aarch64`/`arm64` → **装不了**，看下面的降级路径

## 四、装不了的时候怎么办

| 你的处境 | 可行路径 |
|---|---|
| 手上只有手机 / 纯聊天 AI | 把 PDF 传到一台 Linux 机器（或让有 shell 的 AI 跑），只把 `pdfa check` 的结论贴回来解读 |
| 只有 Mac / Windows | Docker Desktop 起 `ubuntu:22.04`，把 PDF 目录挂进去，在容器里装 |
| 只有 ARM 服务器 | 换 x86_64 机器，或接受 qemu 模拟的性能与稳定性风险 |
| 只是想确认某个 PDF 合不合规、不想装 | 用 veraPDF 官方在线验证器，或 Adobe Acrobat 的预检（Preflight）功能 |

---

相关：[README](../README.md) · [包清单](../manifest.json)
