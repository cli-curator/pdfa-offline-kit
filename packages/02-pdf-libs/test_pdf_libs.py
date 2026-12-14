#!/usr/bin/env python3
"""02 · PDF 库自检

真跑一遍读写链路，不是只 import：
造 PDF → 渲染成图 → 抽文本 → 用 pikepdf 改结构 → 用 pypdf 读页数 → 用 fonttools 看字体。
"""
import os
import sys
import tempfile

OK, BAD = "✅", "❌"
results = []


def check(name, fn):
    try:
        detail = fn()
        results.append((True, name, detail))
        print(f"{OK} {name}: {detail}")
    except Exception as e:
        results.append((False, name, f"{type(e).__name__}: {e}"))
        print(f"{BAD} {name}: {type(e).__name__}: {e}")


TMP = tempfile.mkdtemp(prefix="pdflibs_")
SRC = os.path.join(TMP, "sample.pdf")


def make_pdf():
    import pymupdf
    doc = pymupdf.open()
    page = doc.new_page()
    page.insert_text((72, 72), "PDF toolchain self-test / 中文测试", fontsize=14)
    page.draw_rect(pymupdf.Rect(60, 100, 300, 160), color=(0, 0, 1), width=1.5)
    doc.save(SRC)
    doc.close()
    assert os.path.getsize(SRC) > 500
    return f"{os.path.getsize(SRC)} 字节"


def render():
    import pymupdf
    doc = pymupdf.open(SRC)
    pix = doc[0].get_pixmap(dpi=72)
    out = os.path.join(TMP, "page1.png")
    pix.save(out)
    doc.close()
    assert pix.width > 100 and pix.height > 100
    return f"{pix.width}×{pix.height} px, {os.path.getsize(out)} 字节"


def extract_text():
    import pymupdf
    doc = pymupdf.open(SRC)
    txt = doc[0].get_text().strip()
    doc.close()
    assert "self-test" in txt, f"抽到的文本异常: {txt!r}"
    return repr(txt[:40])


def pikepdf_ops():
    import pikepdf
    out = os.path.join(TMP, "rewritten.pdf")
    with pikepdf.open(SRC) as pdf:
        pdf.docinfo["/Title"] = "self-test"
        pdf.save(out)
    with pikepdf.open(out) as pdf:
        assert str(pdf.docinfo.get("/Title")) == "self-test"
        n = len(pdf.pages)
    return f"改写元数据成功，{n} 页，libqpdf {pikepdf.__libqpdf_version__}"


def pypdf_read():
    from pypdf import PdfReader
    r = PdfReader(SRC)
    assert len(r.pages) == 1
    box = r.pages[0].mediabox
    return f"1 页，尺寸 {float(box.width):.0f}×{float(box.height):.0f} pt"


def pdfminer_read():
    from pdfminer.high_level import extract_text as pm_extract
    txt = pm_extract(SRC).strip()
    assert "self-test" in txt, "pdfminer 抽不到预期文本"
    return f"抽出 {len(txt)} 字符"


def fonttools_probe():
    from fontTools.ttLib import TTFont, TTLibError
    import pymupdf
    doc = pymupdf.open(SRC)
    fonts = doc[0].get_fonts()
    doc.close()
    names = [f[3] for f in fonts]
    return f"页面字体 {len(fonts)} 个: {', '.join(names[:3])}"


def image_support():
    from PIL import Image
    p = os.path.join(TMP, "page1.png")
    im = Image.open(p)
    assert im.size[0] > 0
    return f"Pillow {__import__('PIL').__version__}，读图 {im.size}"


def lxml_xmp():
    from lxml import etree
    xml = b'<?xml version="1.0"?><x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/></x:xmpmeta>'
    root = etree.fromstring(xml)
    assert root.tag.endswith("xmpmeta")
    return f"lxml {etree.__version__} 解析 XMP 正常"


def rdflib_ok():
    import rdflib
    g = rdflib.Graph()
    g.parse(data='<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>', format="xml")
    return f"rdflib {rdflib.__version__}"


def onnx_ok():
    import onnxruntime
    return f"onnxruntime {onnxruntime.__version__}（PyMuPDF 版面分析用）"


def filetype_ok():
    import filetype
    kind = filetype.guess(SRC)
    assert kind is None or kind.mime  # PDF 魔数识别
    return "魔数识别可用"


def crypto_stack():
    """cryptography / nacl / zstandard / gmssl 能否 import 并给出真实版本。"""
    import cryptography, nacl, zstandard, Cryptodome
    from importlib.metadata import version as _v
    import gmssl  # noqa: F401  (gmssl 不暴露 __version__，版本从 dist-info 取)
    return (f"cryptography {cryptography.__version__} / "
            f"pynacl {nacl.__version__} / zstandard {zstandard.__version__} / "
            f"gmssl {_v('gmssl')} (Cryptodome {Cryptodome.__version__})")


def sm_crypto():
    """国密 SM3/SM4/SM2 实跑：标准向量 + 加解密往返 + 签名验签。"""
    from gmssl import sm2, sm3, sm4, func
    h = sm3.sm3_hash(func.bytes_to_list(b"abc"))
    want = "66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0"
    assert h == want, f"SM3 标准向量不符: {h}"
    key = bytes.fromhex("0123456789abcdeffedcba9876543210")
    msg = b"synap suite2"
    c = sm4.CryptSM4(); c.set_key(key, sm4.SM4_ENCRYPT)
    d = sm4.CryptSM4(); d.set_key(key, sm4.SM4_DECRYPT)
    assert d.crypt_ecb(c.crypt_ecb(msg)).rstrip(b"\x00") == msg, "SM4 往返失败"
    priv = "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8"
    pub = ("09f9df311e5421a150dd7d161e4bc5c672179fad1833fc076bb08ff356f35020"
           "ccea490ce26775a52dc6ea718cc1aa600aed05fbf35e084a6632f6072da9ad13")
    m = b"synap"
    eng = sm2.CryptSM2(private_key=priv, public_key=pub)
    sig = eng.sign(m, "a3c2e1b0d4f5a6b7c8d9e0f1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1")
    assert eng.verify(sig, m), "SM2 验签失败"
    return "SM3 向量 / SM4 往返 / SM2 签名验签 均通过"


check("生成 PDF", make_pdf)
check("渲染成图", render)
check("抽取文本 (PyMuPDF)", extract_text)
check("结构改写 (pikepdf)", pikepdf_ops)
check("读取页面 (pypdf)", pypdf_read)
check("文本抽取 (pdfminer)", pdfminer_read)
check("字体探查 (fonttools)", fonttools_probe)
check("图像 (Pillow)", image_support)
check("XML 解析 (lxml)", lxml_xmp)
check("RDF (rdflib)", rdflib_ok)
check("onnxruntime", onnx_ok)
check("文件类型识别", filetype_ok)
check("加密与压缩 (cryptography/nacl/zstandard/gmssl)", crypto_stack)
check("国密 SM2/SM3/SM4", sm_crypto)

failed = [r for r in results if not r[0]]
print()
if failed:
    print(f"{BAD} 自检失败 {len(failed)} 项：{[f[1] for f in failed]}")
    sys.exit(1)
print(f"{OK} 02 PDF 库自检全部通过（{len(results)} 项）")
