# 04 · 可选加密与压缩库 / Optional crypto & compression libraries

**仅当你需要对文件做加密、签名或国密算法（SM2/SM3/SM4）处理时才需要安装；只做 PDF/A 检查与转换的用户可以跳过本包。**

Install only if you need encryption, signing, or SM2/SM3/SM4 processing.
Skip this package if you only check or convert PDF/A files.

| 项 / Item | 说明 / Notes |
|---|---|
| 体积 / Size | 约 9 MB（6 个 wheel） |
| 依赖 / Deps | `pynacl 1.6.2`、`zstandard 0.26.0`、`gmssl 3.2.2`、`pycryptodomex 3.24.2`（gmssl 的硬依赖，必须同包） |
| 前置 / Requires | `01-python-runtime` |
| 是否必需 / Required | **否 / No**。01 / 02 / 03 都不依赖本包 |

## 安装 / Install

```sh
unzip 04-optional-crypto.zip
sudo ./install.sh                 # 装到 /opt，与 01/02/03 同前缀
# 或免 root：
BINDIR=$HOME/.local/bin ./install.sh $HOME/.local
```

自检 6 项，全部用真实数据跑一遍：

```
==> 使用 Python: /opt/py312/python/bin/python3.12 (Python 3.12.16)
==> 安装加密与压缩库（6 个 wheel，全离线）
✅ 模块与版本: pynacl 1.6.2 / zstandard 0.26.0 / gmssl 3.2.2 / pycryptodomex 3.24.2
✅ PyNaCl 签名与对称加密: Ed25519 验签通过 / SecretBox 往返一致
✅ zstandard 压缩往返: 8500 B → 92 B
✅ SM3 标准向量: abc → 66c7f0f4…
✅ SM4 加解密往返: ECB / CBC 往返一致
✅ SM2 签名验签: 签名验签通过，篡改被拒
✅ 04 可选加密与压缩库自检全部通过（6 项）
```

## 卸载 / Uninstall

```sh
/opt/py312/python/bin/python3.12 -m pip uninstall -y pynacl zstandard gmssl pycryptodomex
```

## 说明 / Notes

- 本包**不修改** `pdfa` 命令，也不改变 01 / 02 / 03 的任何行为；不装它，PDF/A 校验与转换完全正常。
- `gmssl` 是纯 Python 实现（10 KB），体积主要来自 `pycryptodomex`（2.2 MB）与 `pynacl`（1.4 MB）。
- 离线安装走 `--no-index`，四个库连同它们的依赖（`cffi`、`pycparser`）都放在 `wheels/` 里，缺一个就会安装失败。
