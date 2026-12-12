#!/usr/bin/env python3.12
"""pdfa — PDF/A 体检与转换工具（基于 veraPDF + Ghostscript + pikepdf）

用法:
  pdfa check  <文件|目录|zip> ...       校验是否为 PDF/A（自动识别等级）
  pdfa info   <文件.pdf>                结构体检：版本/页数/字体嵌入/输出意图/XMP
  pdfa convert <输入.pdf> <输出.pdf>    转换为 PDF/A（默认 2b），转换后自动复验
"""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import zipfile

VERAPDF = os.environ.get("VERAPDF_BIN", "verapdf")
GS = os.environ.get("GS_BIN", "/usr/bin/gs")
PDFA_DEF = os.environ.get("PDFA_DEF", "/opt/pdfa/PDFA_def.ps")
ICC = os.environ.get("ICC_PROFILE", "/usr/share/color/icc/ghostscript/srgb.icc")
FLAVOURS = ["1b", "2b", "2u", "3b", "3u"]


def run(cmd, timeout=300):
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout, p.stderr


def collect(targets):
    """把文件/目录/zip 展开成 pdf 路径列表"""
    out = []
    tmpdirs = []
    for t in targets:
        if os.path.isdir(t):
            for root, _, files in os.walk(t):
                for f in sorted(files):
                    if f.lower().endswith(".pdf"):
                        out.append(os.path.join(root, f))
        elif t.lower().endswith(".zip"):
            d = tempfile.mkdtemp(prefix="pdfa_")
            tmpdirs.append(d)
            with zipfile.ZipFile(t) as z:
                z.extractall(d)
            for root, _, files in os.walk(d):
                for f in sorted(files):
                    if f.lower().endswith(".pdf"):
                        out.append(os.path.join(root, f))
        elif os.path.isfile(t):
            out.append(t)
        else:
            print(f"!! 找不到: {t}", file=sys.stderr)
    return out, tmpdirs


def check_one(path, flavour=None, detail=True):
    cmd = [VERAPDF, "--format", "text"]
    if detail:
        cmd.append("--verbose")
    if flavour:
        cmd += ["-f", flavour]
    cmd.append(path)
    code, out, err = run(cmd)
    lines = [l for l in out.splitlines() if l.strip()]
    status, fl, rules = "ERROR", "", []
    for line in lines:
        m = re.match(r"^(PASS|FAIL|ERROR)\s+(.*)\s+([0-9][abuv]+)$", line.strip())
        if m:
            status, fl = m.group(1), m.group(3)
            continue
        m2 = re.match(r"^FAIL\s+([\w.\-]+)$", line.strip())
        if m2:
            rules.append(m2.group(1))
    if status == "ERROR":
        status = "ERROR"
        rules = [err.strip().splitlines()[-1]] if err.strip() else ["veraPDF 执行失败"]
    return {"file": path, "status": status, "flavour": fl, "failed_rules": rules,
            "rule_count": len(rules)}


def fmt_size(n):
    for u in ("B", "KB", "MB", "GB"):
        if n < 1024 or u == "GB":
            return f"{n:.1f}{u}" if u != "B" else f"{n}B"
        n /= 1024


def info(path):
    import pikepdf
    d = {"file": path, "size": fmt_size(os.path.getsize(path))}
    try:
        with pikepdf.open(path) as pdf:
            d["pages"] = len(pdf.pages)
            d["pdf_version"] = str(pdf.pdf_version)
            d["encrypted"] = pdf.is_encrypted
            root = pdf.Root
            d["has_output_intent"] = "/OutputIntents" in root
            md = root.get("/Metadata")
            d["has_xmp"] = md is not None
            if md is not None:
                try:
                    xml = bytes(md.read_bytes()).decode("utf-8", "ignore")
                    m = re.search(r"pdfaid:part\s*=\s*['\"](\d+)['\"]", xml)
                    c = re.search(r"pdfaid:conformance\s*=\s*['\"]([A-Za-z])['\"]", xml)
                    if m:
                        d["pdfa_claim"] = f"PDF/A-{m.group(1)}{c.group(1) if c else '?'}"
                except Exception:
                    pass
            fonts, not_embedded = [], []
            for p in pdf.pages:
                res = p.get("/Resources", {})
                for fname, font in (res.get("/Font", {}) or {}).items():
                    fd = font.get("/FontDescriptor")
                    base = str(font.get("/BaseFont", "?")).lstrip("/")
                    if base in fonts:
                        continue
                    fonts.append(base)
                    emb = bool(fd and any(k in fd for k in ("/FontFile", "/FontFile2", "/FontFile3")))
                    if not emb:
                        not_embedded.append(base)
            d["fonts"] = fonts
            d["fonts_not_embedded"] = not_embedded
    except Exception as e:
        d["error"] = str(e)
    return d


def convert(src, dst, flavour="2b"):
    os.makedirs(os.path.dirname(os.path.abspath(dst)) or ".", exist_ok=True)
    cmd = [GS, f"-dPDFA={flavour[0]}", "-dBATCH", "-dNOPAUSE", "-dNOOUTERSAVE",
           "-sColorConversionStrategy=RGB", "-sDEVICE=pdfwrite",
           "-dPDFACompatibilityPolicy=1", f"--permit-file-read={ICC}",
           f"-sOutputFile={dst}", PDFA_DEF, src]
    code, out, err = run(cmd, timeout=600)
    ok = os.path.exists(dst) and os.path.getsize(dst) > 0
    return ok, (err or out).strip()


def main():
    ap = argparse.ArgumentParser(prog="pdfa", description="PDF/A 校验与转换")
    sub = ap.add_subparsers(dest="cmd", required=True)

    c = sub.add_parser("check", help="校验 PDF/A 合规性")
    c.add_argument("targets", nargs="+")
    c.add_argument("-f", "--flavour", choices=FLAVOURS, help="指定等级；不给则自动识别")
    c.add_argument("--json", metavar="OUT", help="把结果写成 JSON")
    c.add_argument("-q", "--quiet", action="store_true", help="只输出失败项")

    i = sub.add_parser("info", help="结构体检")
    i.add_argument("file")

    v = sub.add_parser("convert", help="转换为 PDF/A")
    v.add_argument("src")
    v.add_argument("dst")
    v.add_argument("-f", "--flavour", default="2b", choices=FLAVOURS)

    a = ap.parse_args()

    if a.cmd == "check":
        files, tmpdirs = collect(a.targets)
        if not files:
            print("没有找到 PDF 文件")
            return 1
        results = []
        for f in files:
            r = check_one(f, a.flavour, detail=True)
            results.append(r)
            if a.quiet and r["status"] == "PASS":
                continue
            mark = {"PASS": "✅ PASS", "FAIL": "❌ FAIL", "ERROR": "⚠️ ERROR"}[r["status"]]
            print(f"{mark}  {r['flavour'] or '--'}  {f}")
            if r["status"] == "FAIL":
                print(f"        失败规则 {r['rule_count']} 条: {', '.join(r['failed_rules'][:8])}"
                      + (" ..." if r["rule_count"] > 8 else ""))
        n_pass = sum(1 for r in results if r["status"] == "PASS")
        print(f"\n共 {len(results)} 个文件：PASS {n_pass} / FAIL {len(results) - n_pass}")
        if a.json:
            with open(a.json, "w", encoding="utf-8") as fh:
                json.dump(results, fh, ensure_ascii=False, indent=2)
            print(f"JSON 报告：{a.json}")
        return 0 if n_pass == len(results) else 2

    if a.cmd == "info":
        print(json.dumps(info(a.file), ensure_ascii=False, indent=2))
        return 0

    if a.cmd == "convert":
        ok, msg = convert(a.src, a.dst, a.flavour)
        if not ok:
            print("转换失败：" + msg, file=sys.stderr)
            return 1
        r = check_one(a.dst, a.flavour, detail=True)
        print(f"已生成 {a.dst}")
        print(f"复验：{r['status']} PDF/A-{r['flavour'] or a.flavour}"
              + (f"（失败规则 {r['rule_count']} 条：{', '.join(r['failed_rules'][:8])}）" if r["status"] == "FAIL" else ""))
        return 0 if r["status"] == "PASS" else 2


if __name__ == "__main__":
    sys.exit(main())
