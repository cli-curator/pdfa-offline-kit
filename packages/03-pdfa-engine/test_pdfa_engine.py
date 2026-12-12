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


check("veraPDF", verapdf_version)
check("qpdf", qpdf_version)
check("Java 运行时", jre_ok)
check("PDF/A 定义文件", pdfa_def_ok)
check("校验非合规文件（应 FAIL）", validate_fail)
gs_present()
check("转换并复验（应 PASS）", convert_and_pass)

failed = [r for r in results if not r[0]]
print()
if failed:
    print(f"{BAD} 自检失败 {len(failed)} 项：{[f[1] for f in failed]}")
    sys.exit(1)
skipped = [r for r in results if r[2] == "skipped"]
print(f"{OK} 03 PDF/A 引擎自检通过（{len(results)} 项" + (f"，{len(skipped)} 项跳过" if skipped else "") + "）")
