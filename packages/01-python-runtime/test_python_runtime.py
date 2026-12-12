#!/usr/bin/env python3
"""01 · Python 运行时自检

验证：版本、可执行路径、标准库关键模块、site-packages 可写、pip 可用。
不依赖任何第三方包，装完立即能跑。
"""
import json
import os
import sqlite3
import ssl
import sys
import sysconfig
import tempfile
import zlib

OK, BAD = "✅", "❌"
results = []


def check(name, fn):
    try:
        detail = fn()
        results.append((True, name, detail))
        print(f"{OK} {name}: {detail}")
    except Exception as e:
        results.append((False, name, str(e)))
        print(f"{BAD} {name}: {e}")


def ver():
    v = sys.version_info
    assert (v.major, v.minor) == (3, 12), f"期望 3.12.x，实际 {v.major}.{v.minor}"
    return sys.version.split()[0]


def exe():
    assert os.path.isfile(sys.executable), "sys.executable 不存在"
    assert os.access(sys.executable, os.X_OK), "sys.executable 不可执行"
    return sys.executable


def stdlib():
    missing = []
    for m in ("json", "sqlite3", "ssl", "zlib", "hashlib", "xml.etree.ElementTree", "urllib.request"):
        try:
            __import__(m)
        except Exception:
            missing.append(m)
    assert not missing, f"缺失: {missing}"
    return "json/sqlite3/ssl/zlib/hashlib/xml/urllib 均可导入"


def writable():
    sp = sysconfig.get_paths()["purelib"]
    with tempfile.NamedTemporaryFile(dir=sp, suffix=".probe", delete=True) as f:
        f.write(b"ok")
    return sp


def pip_ok():
    import pip  # noqa: F401
    return getattr(pip, "__version__", "已安装")


def tls():
    ctx = ssl.create_default_context()
    assert ctx.minimum_version >= ssl.TLSVersion.TLSv1_2
    return f"OpenSSL {ssl.OPENSSL_VERSION.split()[1]}"


def gzip_roundtrip():
    import gzip
    import io
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb") as g:
        g.write(b"pdf-toolchain")
    buf.seek(0)
    assert gzip.GzipFile(fileobj=buf).read() == b"pdf-toolchain"
    return "压缩/解压正常"


check("Python 版本", ver)
check("解释器路径", exe)
check("标准库", stdlib)
check("site-packages 可写", writable)
check("pip", pip_ok)
check("TLS 1.2+", tls)
check("gzip 往返", gzip_roundtrip)
check("sqlite3 版本", lambda: sqlite3.sqlite_version)
check("zlib 版本", lambda: zlib.ZLIB_VERSION)

failed = [r for r in results if not r[0]]
print()
if failed:
    print(f"{BAD} 自检失败 {len(failed)} 项")
    sys.exit(1)
print(f"{OK} 01 运行时自检全部通过（{len(results)} 项）")
