# Zig 严谨写法加固 · v1.3.5

按上传的《Zig 编译骨架 + Rust 严谨写法》对 `pdfx.zig` 做了一次完整对照与加固。发布包：`/workspace/pdfa-offline-kit-v1.3.5/`；v1.3.4 保持原样未改，校验和不冲突。

## 先说实话：v1.3.4 只用了其中一部分

| 铁律 | v1.3.4 实际状况 | 差距 |
|---|---|---|
| 显式 Allocator + `defer`/`errdefer` | 用了 `ArenaAllocator`，pdfium 资源配对 `defer` | 0 处 `errdefer`；多处临时分配靠 arena 兜底而非显式释放 |
| `union(enum)` + 穷尽 `switch` | 没有状态机；格式用字符串 `if/else` | 无编译期穷尽检查 |
| 精确错误联合 + `?T`，拒绝魔法值 | 用了 `!void`/`![]const u8` | `firstCharIndices` 返回 `-1`、`lastRune` 用 `0`、`bulletText` 用 `ok: bool`；3 处 `catch unreachable`、`concat2` 静默吞 OOM |
| `assert` + `std.testing.allocator` 单测 | 0 处断言、0 个 `test` 块 | 靠外部 107 页比对，没有内建契约与泄漏检测 |
| 显式 `+%`/`+|` 溢出语义 | 0 处 | 计数器在 `ReleaseSafe`/Debug 下有溢出 panic 风险 |

避坑清单里只做到了第 1 点（Arena）和第 4 点（SoA：`nl/nb/nr/nt` 并行数组 + 整型索引）。

## v1.3.5 加固内容

| 项 | 落地 |
|---|---|
| 精确错误集合 | `pub const PdfxError = error{BadArgument, CannotOpenPdf, CannotOpenOutput, WriteFailed, InvalidFormat, OutOfMemory}`；消除全部 `catch unreachable`，`run()` 统一 `try` 向上传播、`main()` 统一打印退出 |
| 拒绝魔法值 | `scanRect`/`firstCharIndices` 改 `?usize`；`lastRune`/`firstRune` 改 `?u21`；`bulletText` 改 `?[]const u8` 且**零分配**；`textInRect` 前驱 `prev` 改 `?usize` |
| 穷尽式分支 | 新增 `pub const Format = enum { text, markdown, json }` + `parseFormat()`，`emit` 用穷尽 `switch` |
| 契约断言 | `decodeRuneAt`、`Extractor.init`、`bucketRange`、`textInRect`、`scanRect`、`run` 入口共 8 处 `std.debug.assert` |
| 对称释放 | `Extractor.deinit()` + 调用处 `errdefer`；`squash`/`bodySize`/`mergeLines`/`markdown`/`jsonEscape`/`emit`/`Extractor.init` 全部补齐 `defer`/`errdefer`；可注入 `testing_alloc` 供测试器检查 |
| 显式溢出语义 | 前缀计数、`epoch`、字符计数、加权直方图累计改 `+%` / `+|` |
| 伴生单测 | 9 个 `test` 块覆盖格式解析、`squash`、UTF-8、`bodySize`、`headingLevel`/`bulletText`、`mergeLines`、`markdown`、`Extractor`、`jsonEscape`，全部配 `std.testing.allocator` |

**单测实际抓到两处真实泄漏**（`bodySize` 的 `hist`、`Extractor.init` 的 `blists`），以及 `bulletText` 每次调用多分配两段临时字符串；三处均已修掉。这在 Debug/ReleaseSafe 下都不是必然崩溃，但正是这份指南要防的隐性缺陷。

## 验证结果

- `zig test pdfx.zig -lc -Llib -lpdfium`：**9/9 全过，零泄漏**；`-O ReleaseSafe` 下同样 9/9 全过。
- `pdfx` ReleaseSmall 71,760 B → **80,656 B**（+8.9 KB）；Zig 工具链仍不进包。
- 与 v1.3.4 逐字节比对（107 页样本）：`text` / `markdown` / `json` / `gopdf` / `kit doctor` / `kit md` / `pdfa info` **全部 `cmp` 一致**。
- 核心-only 与全量两套全新安装、各包 `--strict` 自检、全量 `ldd` 无 `not found`、六个包 `SHA256SUMS.txt` 全部 OK。

体积口径不变：zip 合计约 172.6 MiB；核心-only 净安装 **330.1 MB**，全量净安装 **445.6 MB**。平台底线仍为 Linux x86_64、glibc ≥ 2.38。
