#!/usr/bin/env python3
"""04 · 可选加密与压缩库自检。

不是只 import：每个模块都用真实数据跑一遍（签名验签 / 压缩往返 / 国密标准向量），
任一项失败即以非 0 退出，供 install.sh 判定。
"""
import sys

OK = "\033[32m✅\033[0m"
BAD = "\033[31m❌\033[0m"
results = []


def check(name, fn):
    try:
        detail = fn()
        results.append((True, name, detail))
        print(f"{OK} {name}" + (f": {detail}" if detail else ""))
    except Exception as e:
        results.append((False, name, f"{type(e).__name__}: {e}"))
        print(f"{BAD} {name}: {type(e).__name__}: {e}")


def versions():
    """四个模块能否 import 并给出真实版本；cryptography 属 02，有则一并报。"""
    import nacl, zstandard, Cryptodome
    from importlib.metadata import version as _v
    import gmssl  # noqa: F401  gmssl 不暴露 __version__，版本从 dist-info 取
    line = (f"pynacl {nacl.__version__} / zstandard {zstandard.__version__} / "
            f"gmssl {_v('gmssl')} / pycryptodomex {Cryptodome.__version__}")
    try:
        import cryptography
        line += f" / cryptography {cryptography.__version__}（02 已装）"
    except ImportError:
        line += " / cryptography 未装（属 02）"
    return line


def nacl_roundtrip():
    """Ed25519 签名验签 + SecretBox 加解密往返。"""
    import nacl.signing
    import nacl.secret
    import nacl.utils

    sk = nacl.signing.SigningKey.generate()
    msg = b"offline kit"
    signed = sk.sign(msg)
    sk.verify_key.verify(signed)  # 验签失败会抛异常

    key = nacl.utils.random(nacl.secret.SecretBox.KEY_SIZE)
    box = nacl.secret.SecretBox(key)
    assert box.decrypt(box.encrypt(b"payload")) == b"payload", "SecretBox 往返失败"
    return "Ed25519 验签通过 / SecretBox 往返一致"


def zstd_roundtrip():
    """zstd 压缩与解压往返，并确认确实压缩了。"""
    import zstandard as zstd
    raw = b"pdfa-offline-kit " * 500
    packed = zstd.ZstdCompressor(level=10).compress(raw)
    assert zstd.ZstdDecompressor().decompress(packed) == raw, "解压结果不一致"
    assert len(packed) < len(raw) // 5, f"压缩率异常: {len(packed)}/{len(raw)}"
    return f"{len(raw)} B → {len(packed)} B"


def sm3_vector():
    """SM3 对 'abc' 的标准测试向量。"""
    from gmssl import sm3, func
    got = sm3.sm3_hash(func.bytes_to_list(b"abc"))
    want = "66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0"
    assert got == want, f"向量不符: {got}"
    return "abc → 66c7f0f4…"


def sm4_roundtrip():
    """SM4 ECB / CBC 加解密往返。"""
    from gmssl import sm4
    key = bytes.fromhex("0123456789abcdeffedcba9876543210")
    iv = bytes.fromhex("000102030405060708090a0b0c0d0e0f")
    msg = b"offline kit crypto check"

    enc = sm4.CryptSM4(); enc.set_key(key, sm4.SM4_ENCRYPT)
    dec = sm4.CryptSM4(); dec.set_key(key, sm4.SM4_DECRYPT)
    assert dec.crypt_ecb(enc.crypt_ecb(msg)).rstrip(b"\x00") == msg, "ECB 往返失败"

    # gmssl 的 CryptSM4 没有 set_iv，IV 直接作为 crypt_cbc 的第一个参数
    enc = sm4.CryptSM4(); enc.set_key(key, sm4.SM4_ENCRYPT)
    dec = sm4.CryptSM4(); dec.set_key(key, sm4.SM4_DECRYPT)
    assert dec.crypt_cbc(iv, enc.crypt_cbc(iv, msg)).rstrip(b"\x00") == msg, "CBC 往返失败"
    return "ECB / CBC 往返一致"


def sm2_sign_verify():
    """SM2 签名与验签（固定私钥 + 固定随机数，结果可复现）。"""
    from gmssl import sm2
    priv = "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8"
    pub = ("09f9df311e5421a150dd7d161e4bc5c672179fad1833fc076bb08ff356f35020"
           "ccea490ce26775a52dc6ea718cc1aa600aed05fbf35e084a6632f6072da9ad13")
    eng = sm2.CryptSM2(private_key=priv, public_key=pub)
    msg = b"offline kit"
    sig = eng.sign(msg, "a3c2e1b0d4f5a6b7c8d9e0f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1")
    assert eng.verify(sig, msg), "验签失败"
    assert not eng.verify(sig, b"tampered"), "篡改后仍验签通过"
    return "签名验签通过，篡改被拒"


check("模块与版本 (pynacl/zstandard/gmssl/pycryptodomex)", versions)
check("PyNaCl 签名与对称加密", nacl_roundtrip)
check("zstandard 压缩往返", zstd_roundtrip)
check("SM3 标准向量", sm3_vector)
check("SM4 加解密往返", sm4_roundtrip)
check("SM2 签名验签", sm2_sign_verify)

failed = [r for r in results if not r[0]]
print()
if failed:
    print(f"{BAD} 自检失败 {len(failed)} 项：{[f[1] for f in failed]}")
    sys.exit(1)
print(f"{OK} 04 可选加密与压缩库自检全部通过（{len(results)} 项）")
