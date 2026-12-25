# 中央管理器（kit）· 简化版原型

在所有散装工具之上加一层**动词调度**：人敲一个短动词、AI 读同一张能力目录，
由管理器统一解析选项、拼参数、走子进程调用，并回收退出码与可选 JSON 回执。
工具箱本身零 AI。

## 调用有多轻松

```sh
kit report.pdf              # 直接给文件 → 默认速览（结构信息 + 合规校验）
kit check report.pdf        # 动词，等同于 kit C1 report.pdf（短代码仍保留）
kit md report.pdf -o a.md   # 统一 -o，不必记底层工具怎么写输出
kit convert report.pdf      # 默认 -f 2b，自动派生 report.pdfa.pdf
kit fix report.pdf          # 组合流程：转 PDF/A + 自动复验，一步到位
kit compare report.pdf      # 双后端各抽一遍，交叉核对
kit --json check report.pdf # 统一 JSON 回执，给 AI 解析
kit --dry -v fix report.pdf # 只看将执行的命令，不真跑
kit doctor                  # 哪些代码就绪、哪些缺可选包
```

## 逻辑上的优化

1. **一词一码**：`check`/`C1`、`md`/`T2` 等，动词与短代码同源，全写在 `catalog.json`，加工具只改 JSON、不改 Go 代码
2. **敲文件就能用**：首个参数若是存在的文件，自动走 `summary` 流程
3. **通用选项只实现一次**：`-o`、`--json`、`--dry`、`-v`、`-q` 由管理器统一拦截，底层工具各记各的写法这件事消失了
4. **聪明默认值**：`convert` 默认 `-f 2b` 并自动派生 `*.pdfa.pdf`；`setmeta` 默认派生 `*.meta.pdf` 不覆盖原稿
5. **组合流程是数据**：`fix`、`compare`、`summary` 都在目录 JSON 的 `flows` 里，前一步产物自动喂给下一步，失败即停
6. **批量**：支持 `kit check *.pdf`；拼写错了给最接近的动词提示（`chek` → `check`）

## 实现要点

- 单文件纯 Go 二进制 2.41 MB（`CGO_ENABLED=0`、无第三方依赖、无 cgo）
- 驱动方式：子进程 IPC；C ABI 只留在 `pdfatool` 内部调 `libpdfium.so`；不用 Wasm
- 安全：动词来自白名单，`exec.Command` 直接调用，不过 shell，无命令注入
- 退出码：0 成功；底层原码透传；2 未知动词；3 缺可选包

## 顺带发现的两个既有缺陷（待 v1.3.3 修）

1. `install.sh` 生成的 `pdfa` 包装脚本里 `export ICC_PROFILE=""` 会清空用户设置，
   而 01 包未带 `srgb.icc`，导致 `pdfa convert` 开箱即报「缺少 ICC 配置文件」。
   修法：随 01 包带一份 `srgb.icc`（7.6 KB），包装脚本改为 `ICC_PROFILE="${ICC_PROFILE:-<包内路径>}"`。
2. 该修完后 `kit fix` 全链即可跑通。
