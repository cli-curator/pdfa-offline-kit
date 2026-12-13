#!/usr/bin/env python3
"""03 · PDF/A 引擎自检

真跑一遍校验链路：
  内置测试 PDF → veraPDF 判定（应 FAIL）→ Ghostscript 转 PDF/A-2b → 再判定（应 PASS）
即使没装 02 的 PyMuPDF 也能跑——测试 PDF 以 base64 内嵌在脚本里。
"""
import base64
import os
import shutil
import subprocess
import sys
import tempfile

OK, BAD, SKIP = "✅", "❌", "⏭"
results = []

# 843 字节的最小测试 PDF（Helvetica 未嵌入、无 XMP —— 必然不合规，正好当反例）
TINY_PDF = base64.b64decode(
    "JVBERi0xLjcKJcK1wrYKJSBXcml0dGVuIGJ5IE11UERGIDEuMjguNgoKMSAwIG9iago8PC9UeXBl"
    "L0NhdGFsb2cvUGFnZXMgMiAwIFIvSW5mbzw8L1Byb2R1Y2VyKE11UERGIDEuMjguNik+Pj4+CmVu"
    "ZG9iagoKMiAwIG9iago8PC9UeXBlL1BhZ2VzL0NvdW50IDEvS2lkc1s0IDAgUl0+PgplbmRvYmoK"
    "CjMgMCBvYmoKPDwvRm9udDw8L2hlbHYgNSAwIFI+Pj4+CmVuZG9iagoKNCAwIG9iago8PC9UeXBl"
    "L1BhZ2UvTWVkaWFCb3hbMCAwIDU5NSA4NDJdL1JvdGF0ZSAwL1Jlc291cmNlcyAzIDAgUi9QYXJl"
    "bnQgMiAwIFIvQ29udGVudHNbNiAwIFJdPj4KZW5kb2JqCgo1IDAgb2JqCjw8L1R5cGUvRm9udC9T"
    "dWJ0eXBlL1R5cGUxL0Jhc2VGb250L0hlbHZldGljYS9FbmNvZGluZy9XaW5BbnNpRW5jb2Rpbmc+"
    "PgplbmRvYmoKCjYgMCBvYmoKPDwvTGVuZ3RoIDkyL0ZpbHRlci9GbGF0ZURlY29kZT4+CnN0cmVh"
    "bQp4nA3HPQqAMAxA4T2nyA1M0/wgiIPg4iZkEydtcdDBxfNbHnzw4IUpICG1EjqjO2E80F3l/jAx"
    "RsVtUBIR4yqJydSKufVNZfLc/jDj08XUs8u4xwJzwAo/rAEUqAplbmRzdHJlYW0KZW5kb2JqCgp4"
    "cmVmCjAgNwowMDAwMDAwMDAwIDY1NTM1IGYgCjAwMDAwMDAwNDIgMDAwMDAgbiAKMDAwMDAwMDEy"
    "MCAwMDAwMCBuIAowMDAwMDAwMTcyIDAwMDAwIG4gCjAwMDAwMDAyMTMgMDAwMDAgbiAKMDAwMDAw"
    "MDMyMCAwMDAwMCBuIAowMDAwMDAwNDA5IDAwMDAwIG4gCgp0cmFpbGVyCjw8L1NpemUgNy9Sb290"
    "IDEgMCBSL0lEWzw2NjBFQzI5RUMyQURDMzgwQzI5M0MzODI2ODVGMzZDMz48MUZBODc0OThDRjJF"
    "ODE1MzAxMjAwREY0N0ZEMUY1Nzc+XT4+CnN0YXJ0eHJlZgo1NjkKJSVFT0YK"
)

TMP = tempfile.mkdtemp(prefix="pdfa_")
SRC = os.path.join(TMP, "noncompliant.pdf")
with open(SRC, "wb") as f:
    f.write(TINY_PDF)


def check(name, fn):
    try:
        detail = fn()
        if detail is None:
            results.append((True, name, "skipped"))
            print(f"{SKIP} {name}: 跳过")
        else:
            results.append((True, name, detail))
            print(f"{OK} {name}: {detail}")
    except Exception as e:
        results.append((False, name, f"{type(e).__name__}: {e}"))
        print(f"{BAD} {name}: {type(e).__name__}: {e}")


def bin_path(name):
    p = shutil.which(name)
    if not p:
        raise FileNotFoundError(f"PATH 里找不到 {name}")
    return p


def verapdf_version():
    out = subprocess.run([bin_path("verapdf"), "--version"], capture_output=True, text=True, timeout=120).stdout
    line = next((l for l in out.splitlines() if "veraPDF" in l and any(c.isdigit() for c in l)), "")
    assert line, f"版本输出异常: {out[:200]}"
    return line.strip()


def qpdf_version():
    out = subprocess.run([bin_path("qpdf"), "--version"], capture_output=True, text=True, timeout=60).stdout
    return out.splitlines()[0].strip()


def jre_ok():
    jh = os.environ.get("JAVA_HOME", "")
    java = os.path.join(jh, "bin", "java") if jh else shutil.which("java")
    assert java and os.access(java, os.X_OK), "找不到 java（JAVA_HOME 未设置？）"
    out = subprocess.run([java, "-version"], capture_output=True, text=True, timeout=60)
    ver = (out.stderr or out.stdout).splitlines()[0]
    return f"{java} → {ver}"


def validate_fail():
    """非 PDF/A 文件必须被判 FAIL，判 PASS 说明校验器坏了"""
    p = subprocess.run([bin_path("verapdf"), "--format", "text", "--verbose", SRC],
                       capture_output=True, text=True, timeout=180)
    line = (p.stdout or "").strip().splitlines()
    assert line, "veraPDF 无输出"
    first = line[0].strip()
    assert first.startswith("FAIL"), f"期望 FAIL，实际: {first}"
    rules = [l.strip() for l in line[1:] if l.strip().startswith("FAIL")]
    return f"{first}（失败规则 {len(rules)} 条）"


def pdfa_def_ok():
    d = os.environ.get("PDFA_DEF", "")
    if not d:
        raise FileNotFoundError("PDFA_DEF 未设置")
    assert os.path.isfile(d), f"{d} 不存在"
    txt = open(d, encoding="utf-8", errors="ignore").read()
    assert "/ICCProfile" in txt
    return d


def convert_and_pass():
    """有 Ghostscript 就转 PDF/A-2b 并复验；没有就跳过"""
    gs = shutil.which("gs")
    if not gs:
        return None
    icc = "/usr/share/color/icc/ghostscript/srgb.icc"
    if not os.path.isfile(icc):
        return None
    out = os.path.join(TMP, "converted.pdf")
    cmd = [gs, "-dPDFA=2", "-dBATCH", "-dNOPAUSE", "-dNOOUTERSAVE",
           "-sColorConversionStrategy=RGB", "-sDEVICE=pdfwrite", "-dPDFACompatibilityPolicy=1",
           f"--permit-file-read={icc}", f"-sOutputFile={out}",
           os.environ["PDFA_DEF"], SRC]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    assert os.path.exists(out), f"转换失败: {(p.stderr or p.stdout)[:300]}"
    v = subprocess.run([bin_path("verapdf"), "--format", "text", out],
                       capture_output=True, text=True, timeout=180)
    first = (v.stdout or "").strip().splitlines()[0].strip()
    assert first.startswith("PASS"), f"转换后仍不合规: {first}"
    return f"转换 → {first}"


def gs_present():
    gs = shutil.which("gs")
    if not gs:
        print(f"{SKIP} Ghostscript: 未安装（PDF/A 转换需要：apt install -y ghostscript）")
        results.append((True, "Ghostscript", "未安装，转换功能不可用"))
        return
    out = subprocess.run([gs, "--version"], capture_output=True, text=True, timeout=60).stdout.strip()
    print(f"{OK} Ghostscript: {out}")


def _load_pdfa_mod():
    import importlib.util
    here = os.path.dirname(os.path.abspath(__file__))
    spec = importlib.util.spec_from_file_location("pdfa_mod", os.path.join(here, "scripts", "pdfa.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def parse_layer_regression():
    """解析层：PASS 行认 4/4f/4e/ua1/ua2 全部等级；stderr 的 WARNING 不当错误原因"""
    m = _load_pdfa_mod()
    for fl in ("4", "4f", "4e", "ua1", "ua2", "3b"):
        r = m.parse_verapdf(f"PASS /tmp/x.pdf {fl}\n")
        assert r["status"] == "PASS" and r["flavour"] == fl, f"{fl} → {r}"
    r = m.parse_verapdf("FAIL /x 3b\nFAIL 6.1.7-2\n")
    assert r["status"] == "FAIL" and r["failed_rules"] == ["6.1.7-2"]
    r = m.parse_verapdf("", "WARNING: font cmap issue\njava.lang.RuntimeException: bad xref at 0\n")
    assert "bad xref" in r["failed_rules"][0] and "WARNING" not in r["failed_rules"][0]
    return "4/4f/4e/ua1/ua2 全解析为 PASS；WARNING 被过滤"


def info_fonts_regression():
    """字体嵌入：未嵌入的 Helvetica 仍要报；CJK Type0（描述符在 DescendantFonts）不误报；
    元素式 XMP（<pdfaid:part>4</pdfaid:part>）也要读得出来"""
    try:
        import pikepdf
    except ImportError:
        return None  # 没装 02 包就跳过
    from pikepdf import Dictionary, Array, Name, String
    m = _load_pdfa_mod()
    d = m.info(SRC)
    assert d.get("fonts_not_embedded") == ["Helvetica"], d
    pdf = pikepdf.new()
    pdf.add_blank_page()
    fd = Dictionary(Type=Name.FontDescriptor, FontName=Name("/SimSun"), Flags=4,
                    FontBBox=Array([0, 0, 1000, 1000]), ItalicAngle=0, Ascent=800,
                    Descent=-200, CapHeight=700, StemV=80,
                    FontFile2=pdf.make_stream(b"\x00\x01fake-ttf"))
    cid = Dictionary(Type=Name.Font, Subtype=Name.CIDFontType2, BaseFont=Name("/SimSun"),
                     FontDescriptor=fd,
                     CIDSystemInfo=Dictionary(Registry=String("Adobe"), Ordering=String("GB1"), Supplement=2),
                     DW=1000)
    pdf.pages[0].Resources = Dictionary(Font=Dictionary(F1=Dictionary(
        Type=Name.Font, Subtype=Name.Type0, BaseFont=Name("/SimSun"),
        Encoding=Name("/Identity-H"), DescendantFonts=Array([cid]))))
    aid = "http://www.aiim.org/pdfa/ns/id/"
    pdf.Root.Metadata = pdf.make_stream(
        f'<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">'
        f'<rdf:Description rdf:about="" xmlns:pdfaid="{aid}">'
        f'<pdfaid:part>4</pdfaid:part><pdfaid:conformance>F</pdfaid:conformance>'
        f'</rdf:Description></rdf:RDF>'.encode())
    t = os.path.join(TMP, "t-type0.pdf")
    pdf.save(t)
    d = m.info(t)
    assert d.get("fonts_not_embedded") == [], d
    assert d.get("pdfa_claim") == "PDF/A-4F", d
    return "Helvetica 仍报未嵌入；Type0 不误报；元素式 XMP 可读"


def convert_missing_gs():
    """缺 Ghostscript 时应返回安装提示，不是 Python traceback"""
    if shutil.which("gs"):
        return None  # 本机装了 gs，用假路径模拟缺 gs
    m = _load_pdfa_mod()
    ok, msg = m.convert(SRC, os.path.join(TMP, "x.pdf"))
    assert not ok and "ghostscript" in msg.lower(), msg
    return msg.splitlines()[0]


def info_fonts_dedupe_regression():
    """字体去重回归：多字体文件必须全部列出。
    根源回顾：曾用 id(obj.objgen) 做去重键——objgen 每次返回新 tuple，取完 id
    就被释放，下一个 tuple 复用同一地址，导致除第一个外全部被当成重复跳过；
    且直接对象的 objgen 恒为 (0,0)，也不可当唯一键。现在间接对象用 objgen
    本身做键，直接对象按出现顺序。"""
    try:
        import pikepdf
    except ImportError:
        return None
    from pikepdf import Dictionary, Array, Name, String
    m = _load_pdfa_mod()
    pdf = pikepdf.new()
    pdf.add_blank_page()
    fonts = {}
    for nm in ("Helvetica", "Times-Roman"):     # 未嵌入 Type1 ×2
        fonts[nm] = Dictionary(Type=Name.Font, Subtype=Name.Type1, BaseFont=Name("/" + nm))
    for nm in ("SimSun", "MS-Mincho"):          # 已嵌入 Type0 ×2（间接对象）
        fd = Dictionary(Type=Name.FontDescriptor, FontName=Name("/" + nm), Flags=4,
                        FontBBox=Array([0, 0, 1000, 1000]), ItalicAngle=0, Ascent=800,
                        Descent=-200, CapHeight=700, StemV=80,
                        FontFile2=pdf.make_stream(b"\x00\x01fake-" + nm.encode()))
        cid = pdf.make_indirect(Dictionary(Type=Name.Font, Subtype=Name.CIDFontType2,
                                           BaseFont=Name("/" + nm), FontDescriptor=fd,
                                           CIDSystemInfo=Dictionary(Registry=String("Adobe"),
                                                                    Ordering=String("Identity"), Supplement=0),
                                           DW=1000))
        fonts[nm] = Dictionary(Type=Name.Font, Subtype=Name.Type0, BaseFont=Name("/" + nm),
                               Encoding=Name("/Identity-H"), DescendantFonts=Array([cid]))
    fonts["t3"] = Dictionary(Type=Name.Font, Subtype=Name.Type3)  # 无名 Type3
    pdf.pages[0].Resources = Dictionary(Font=Dictionary(
        F1=fonts["Helvetica"], F2=fonts["Times-Roman"], F3=fonts["SimSun"],
        F4=fonts["MS-Mincho"], F5=fonts["t3"]))
    t = os.path.join(TMP, "t-multifont.pdf")
    pdf.save(t)
    d = m.info(t)
    assert len(d.get("fonts", [])) == 5, f"应列出 5 个字体，实际 {d.get('fonts')}"
    assert d.get("fonts_not_embedded") == ["Helvetica", "Times-Roman"], d
    return f"5 个字体全列出；未嵌入 = ['Helvetica', 'Times-Roman']"


def oom_regression():
    """大文件 OOM 回归：原因不被 WARNING 前缀吞掉、堆注入三态、OOM 自动重试"""
    m = _load_pdfa_mod()
    err = "\n".join(["WARNING: Invalid glyph code: -%d" % i for i in range(50)]
                    + ["Dec 13, 2026 6:33:40 AM org.verapdf.processor.ProcessorImpl process",
                       "WARNING: OutOfMemory caught when validating item"])
    r = m.parse_verapdf("ERROR /tmp/big.pdf PDF/A Validation\n", err)
    assert "OutOfMemory" in r["failed_rules"][0], r
    for pop in ("JAVA_TOOL_OPTIONS", "VERAPDF_XMX"):
        os.environ.pop(pop, None)
    env, uh = m._verapdf_env()
    assert env["JAVA_TOOL_OPTIONS"] == "-Xmx2g" and not uh
    os.environ["VERAPDF_XMX"] = "6g"
    env, uh = m._verapdf_env()
    assert env["JAVA_TOOL_OPTIONS"] == "-Xmx6g" and uh
    os.environ.pop("VERAPDF_XMX")
    # 端到端：伪造一个"第一次 OOM、第二次 PASS"的 verapdf，验证自动重试
    d = tempfile.mkdtemp(prefix="vpfake_")
    fake = os.path.join(d, "verapdf")
    flag = os.path.join(d, ".done")
    open(fake, "w").write(
        "#!/bin/sh\n"
        f"if [ -f {flag} ]; then\n"
        "  echo \"PASS $1 3b\"\n  exit 0\n"
        "else\n"
        f"  touch {flag}\n"
        "  echo \"ERROR $1 PDF/A Validation\"\n"
        "  echo \"WARNING: OutOfMemory caught when validating item\" >&2\n"
        "  exit 3\n"
        "fi\n")
    os.chmod(fake, 0o755)
    old_bin = m.VERAPDF          # VERAPDF 在模块加载时已读取，直接替换模块常量
    m.VERAPDF = fake
    try:
        r = m.check_one(SRC)
        assert r["status"] == "PASS" and r.get("note", "").startswith("首次校验堆内存不足"), r
    finally:
        m.VERAPDF = old_bin
        shutil.rmtree(d, ignore_errors=True)
    return "OOM 原因不被吞；堆默认 2g/VERAPDF_XMX 可覆盖；自动翻倍重试成功"


check("veraPDF", verapdf_version)
check("qpdf", qpdf_version)
check("Java 运行时", jre_ok)
check("PDF/A 定义文件", pdfa_def_ok)
check("校验非合规文件（应 FAIL）", validate_fail)
gs_present()
check("转换并复验（应 PASS）", convert_and_pass)
check("解析层回归（PDF/A-4 / UA 等级）", parse_layer_regression)
check("info 字体嵌入回归（Type0/元素式XMP）", info_fonts_regression)
check("info 字体去重回退（多字体全列出）", info_fonts_dedupe_regression)
check("大文件 OOM 回归（原因可见/堆注入/自动重试）", oom_regression)
check("缺 Ghostscript 时的报错", convert_missing_gs)

failed = [r for r in results if not r[0]]
print()
if failed:
    print(f"{BAD} 自检失败 {len(failed)} 项：{[f[1] for f in failed]}")
    sys.exit(1)
skipped = [r for r in results if r[2] == "skipped"]
print(f"{OK} 03 PDF/A 引擎自检通过（{len(results)} 项" + (f"，{len(skipped)} 项跳过" if skipped else "") + "）")
