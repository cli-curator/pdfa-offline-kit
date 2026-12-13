#!/usr/bin/env python3.12
"""pdfa — PDF/A 体检与转换工具（基于 veraPDF + Ghostscript + pikepdf）

用法:
  pdfa check  <文件|目录|zip> ...       校验是否为 PDF/A（自动识别等级）
  pdfa info   <文件.pdf>                结构体检：版本/页数/字体嵌入/输出意图/XMP
  pdfa convert <输入.pdf> <输出.pdf>    转换为 PDF/A（默认 2b），转换后自动复验

校验等级支持 veraPDF 全集（含 PDF/A-4 与 UA）；转换只支持 1/2/3 代——
Ghostscript 的 -dPDFA 生成不了 PDF/A-4，不让用户选到转不出来的等级。
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

VERAPDF = os.environ.get("VERAPDF_BIN", "verapdf")
GS = os.environ.get("GS_BIN", "/usr/bin/gs")
PDFA_DEF = os.environ.get("PDFA_DEF", "/opt/pdfa/PDFA_def.ps")
ICC = os.environ.get("ICC_PROFILE", "/usr/share/color/icc/ghostscript/srgb.icc")

# 校验：veraPDF 能判的全部等级
CHECK_FLAVOURS = ["1a", "1b", "2a", "2b", "2u", "3a", "3b", "3u", "4", "4f", "4e", "ua1", "ua2"]
# 转换：Ghostscript 实际能生成的等级（只有 1/2/3 代）
CONVERT_FLAVOURS = ["1b", "2b", "2u", "3b", "3u"]

# 兼容旧脚本里的 FLAVOURS 名字（转换语义）
FLAVOURS = CONVERT_FLAVOURS

# veraPDF 文本输出的判定行：最后一列是等级（4f / 4 / ua1 / 3b …）
FLAVOUR_RE = re.compile(r"^(PASS|FAIL|ERROR)\s+(.+?)\s+([0-9][a-z]{0,2}|ua[12])\s*$", re.I)
RULE_RE = re.compile(r"^FAIL\s+([\w.\-]+)$", re.I)
FF_KEYS = ("/FontFile", "/FontFile2", "/FontFile3")


def run(cmd, timeout=300, env=None):
    """子进程统一入口：缺可执行、超时都返回友好消息，不抛 traceback"""
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=env)
    except FileNotFoundError:
        return 127, "", f"找不到可执行文件: {cmd[0]}"
    except subprocess.TimeoutExpired:
        return 124, "", f"执行超时（>{timeout}s）: {cmd[0]}"
    return p.returncode, p.stdout, p.stderr


# veraPDF 是 Java 程序，默认堆太小，大文件会中途 OutOfMemory。
# 默认给 -Xmx2g；VERAPDF_XMX=4g 可覆盖（优先级最高）；
# 用户自己设了 JAVA_TOOL_OPTIONS 时不碰，避免双重点击。
def _verapdf_env():
    env = dict(os.environ)
    xmx = os.environ.get("VERAPDF_XMX")
    if xmx:
        env["JAVA_TOOL_OPTIONS"] = f"-Xmx{xmx}"
        return env, True
    if "JAVA_TOOL_OPTIONS" in env:
        return env, True
    env["JAVA_TOOL_OPTIONS"] = "-Xmx2g"
    return env, False


def parse_verapdf(out, err=""):
    """解析 veraPDF --format text 的输出。

    返回 {status, flavour, failed_rules, rule_count}。
    判定行认 4/4f/4e/ua1/ua2 等全部等级；整段无判定行视为 ERROR，原因按
    以下顺序取：stdout 的 ERROR 行 → stderr 尾部非 WARNING 行 → stderr 尾部
    含 OutOfMemory/Exception/Error 的行（WARNING 前缀不吞掉真正的错误）；
    纯时间戳日志行不当原因。
    """
    status, fl, rules = None, "", []
    for line in (l for l in out.splitlines() if l.strip()):
        m = FLAVOUR_RE.match(line.strip())
        if m:
            status, fl = m.group(1).upper(), m.group(3).lower()
            continue
        m2 = RULE_RE.match(line.strip())
        if m2:
            rules.append(m2.group(1))
    if status is None:
        KEY = ("OUTOFMEMORY", "EXCEPTION", "ERROR")
        DATELOG = re.compile(r"^[A-Z][a-z]{2} \d{1,2}, \d{4} ")
        # stdout 的 ERROR 行（如 "ERROR <file> PDF/A Validation"）只说明崩了，
        # 真正原因在 stderr：取尾部非 WARNING 行，或含关键词的行（OOM 带 WARNING 前缀也不能漏）
        err_lines = [l.strip() for l in err.splitlines() if l.strip()]
        cause = next((l for l in reversed(err_lines)
                      if (not l.upper().startswith("WARNING") or any(k in l.upper() for k in KEY))
                      and not (DATELOG.match(l) and not any(k in l.upper() for k in KEY))), None)
        err_line = next((l.strip() for l in out.splitlines()
                         if l.strip().upper().startswith("ERROR")), None)
        reason = " — ".join(x for x in (err_line, cause) if x) or "veraPDF 执行失败（无判定行输出）"
        return {"status": "ERROR", "flavour": "",
                "failed_rules": [reason],
                "rule_count": 1}
    return {"status": status, "flavour": fl, "failed_rules": rules, "rule_count": len(rules)}


def check_one(path, flavour=None, detail=True):
    cmd = [VERAPDF, "--format", "text"]
    if detail:
        cmd.append("--verbose")
    if flavour:
        cmd += ["-f", flavour]
    cmd.append(path)
    env, user_heap = _verapdf_env()
    code, out, err = run(cmd, env=env)
    r = parse_verapdf(out, err)
    r["file"] = path
    r["exit_code"] = code
    # 堆不足自动重试一次：默认堆 2g 不够时翻倍到 4g；用户自己定了堆就不插手，只给提示
    reason = r["failed_rules"][0] if r["failed_rules"] else ""
    if "OutOfMemory" in reason:
        if not user_heap:
            env2 = dict(env)
            env2["JAVA_TOOL_OPTIONS"] = "-Xmx4g"
            code2, out2, err2 = run(cmd, env=env2)
            r2 = parse_verapdf(out2, err2)
            if "OutOfMemory" not in str(r2["failed_rules"]):
                r = r2
                r["file"] = path
                r["exit_code"] = code2
                r["note"] = "首次校验堆内存不足，已自动以 -Xmx4g 重试"
        else:
            r["note"] = f"堆内存不足；当前堆来自你的设置，可用 VERAPDF_XMX 加大后重试（如 VERAPDF_XMX=4g）"
    if r["status"] == "ERROR" and "找不到可执行文件" in r["failed_rules"][0]:
        r["failed_rules"][0] += "——请确认 03 包已安装（verapdf 命令可用），或设 VERAPDF_BIN"
    return r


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


def fmt_size(n):
    for u in ("B", "KB", "MB", "GB"):
        if n < 1024 or u == "GB":
            return f"{n:.1f}{u}" if u != "B" else f"{n}B"
        n /= 1024


def _desc_has_fontfile(fd):
    return fd is not None and any(k in fd for k in FF_KEYS)


def font_is_embedded(font):
    """嵌入判断：Type3 字形程序在内容流里（视为已嵌入）；顶层 FontDescriptor 或
    DescendantFonts 各后代的 FontDescriptor 里任一有 FontFile* 即算嵌入。
    覆盖 CJK Type0 复合字体（描述符在 DescendantFonts[0]，顶层没有）。"""
    if str(font.get("/Subtype", "")) == "/Type3":
        return True
    if _desc_has_fontfile(font.get("/FontDescriptor")):
        return True
    try:
        for d in font.get("/DescendantFonts") or []:
            if _desc_has_fontfile(d.get("/FontDescriptor")):
                return True
    except Exception:
        pass
    return False


def font_name(font):
    """字体显示名；无 BaseFont 的 Type3 不显示成 ?"""
    base = str(font.get("/BaseFont", "")).lstrip("/")
    if base:
        return base
    return "Type3(unnamed)" if str(font.get("/Subtype", "")) == "/Type3" else "(unnamed)"


def iter_font_dicts(pdf):
    """遍历文件内全部字体对象：页面资源 + 文件所有间接对象（覆盖 AcroForm、
    表单 XObject 里的字体）。页面资源里可能还有直接写的字典，也一并收。"""
    import pikepdf
    seen = []
    yield_ids = set()

    def maybe(obj):
        try:
            if isinstance(obj, pikepdf.Dictionary) and str(obj.get("/Type", "")) == "/Font":
                try:
                    # 间接对象用 (objnum, gen) 做键——可哈希且唯一。
                    # 直接对象全部报 (0,0)（"无对象"标记），不能当键，退化用出现顺序。
                    k = obj.objgen if obj.is_indirect else ("direct", len(seen))
                except Exception:
                    k = ("direct", len(seen))
                if k not in yield_ids:
                    yield_ids.add(k)
                    seen.append(obj)
                    return obj
        except Exception:
            pass
        return None

    for obj in pdf.pages:
        res = obj.get("/Resources", {})
        for _, f in (res.get("/Font", {}) or {}).items():
            maybe(f)
    try:
        for obj in pdf.objects:
            maybe(obj)
    except Exception:
        pass
    return seen


def parse_xmp_claim(xml):
    """XMP 里 pdfaid 声明：属性写法 pdfaid:part="3" 与元素写法
    <pdfaid:part>3</pdfaid:part> 都认；PDF/A-4 没有 conformance 字母时不补 ?"""
    m = (re.search(r"pdfaid:part\s*=\s*['\"](\d+)['\"]", xml)
         or re.search(r"<pdfaid:part>\s*(\d+)\s*</pdfaid:part>", xml))
    if not m:
        return None
    c = (re.search(r"pdfaid:conformance\s*=\s*['\"]([A-Za-z])['\"]", xml)
         or re.search(r"<pdfaid:conformance>\s*([A-Za-z])\s*</pdfaid:conformance>", xml))
    return "PDF/A-" + m.group(1) + (c.group(1) if c else "")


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
                    claim = parse_xmp_claim(xml)
                    if claim:
                        d["pdfa_claim"] = claim
                except Exception:
                    pass
            fonts, not_embedded = [], []
            for font in iter_font_dicts(pdf):
                name = font_name(font)
                if name in fonts:
                    continue
                fonts.append(name)
                if not font_is_embedded(font):
                    not_embedded.append(name)
            d["fonts"] = fonts
            d["fonts_not_embedded"] = not_embedded
    except Exception as e:
        d["error"] = str(e)
    return d


def precheck_convert():
    """转换前置检查：缺什么用人话说什么，附安装命令"""
    problems = []
    if shutil.which(GS) is None:
        problems.append(f"找不到 Ghostscript（{GS}）。安装：sudo apt install ghostscript 或 sudo dnf install ghostscript")
    if not os.path.isfile(PDFA_DEF):
        problems.append(f"缺少 PDFA_def.ps（{PDFA_DEF}）。重装 03 包，或设环境变量 PDFA_DEF 指向该文件")
    if not os.path.isfile(ICC):
        problems.append(f"缺少 ICC 配置文件（{ICC}）。装 ghostscript 会一并提供，或设环境变量 ICC_PROFILE")
    return problems


def convert(src, dst, flavour="2b"):
    if not os.path.isfile(src):
        return False, f"输入文件不存在: {src}"
    problems = precheck_convert()
    if problems:
        return False, "\n".join(problems)
    os.makedirs(os.path.dirname(os.path.abspath(dst)) or ".", exist_ok=True)
    cmd = [GS, f"-dPDFA={flavour[0]}", "-dBATCH", "-dNOPAUSE", "-dNOOUTERSAVE",
           "-sColorConversionStrategy=RGB", "-sDEVICE=pdfwrite",
           "-dPDFACompatibilityPolicy=1", f"--permit-file-read={ICC}",
           f"-sOutputFile={dst}", PDFA_DEF, src]
    code, out, err = run(cmd, timeout=600)
    if code in (127, 124):
        return False, err
    ok = os.path.exists(dst) and os.path.getsize(dst) > 0
    return ok, (err or out).strip()


def main():
    ap = argparse.ArgumentParser(prog="pdfa", description="PDF/A 校验与转换")
    sub = ap.add_subparsers(dest="cmd", required=True)

    c = sub.add_parser("check", help="校验 PDF/A 合规性")
    c.add_argument("targets", nargs="+")
    c.add_argument("-f", "--flavour", choices=CHECK_FLAVOURS,
                   help="指定等级（1a…ua2 全集，含 PDF/A-4 与 UA）；不给则自动识别")
    c.add_argument("--json", metavar="OUT", help="把结果写成 JSON")
    c.add_argument("-q", "--quiet", action="store_true", help="只输出失败项")

    i = sub.add_parser("info", help="结构体检")
    i.add_argument("file")

    v = sub.add_parser("convert", help="转换为 PDF/A")
    v.add_argument("src")
    v.add_argument("dst")
    v.add_argument("-f", "--flavour", default="2b", choices=CONVERT_FLAVOURS,
                   help="目标等级（仅 1/2/3 代；Ghostscript 生成不了 PDF/A-4）")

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
            elif r["status"] == "ERROR":
                extra = ""
                if r.get("note"):
                    extra += f"（{r['note']}）"
                if r.get("exit_code") not in (None, 0, 127, 124):
                    extra += f"（veraPDF 退出码 {r['exit_code']}）"
                print(f"        {r['failed_rules'][0]}{extra}")
        n_pass = sum(1 for r in results if r["status"] == "PASS")
        n_err = sum(1 for r in results if r["status"] == "ERROR")
        print(f"\n共 {len(results)} 个文件：PASS {n_pass} / FAIL {len(results) - n_pass - n_err}"
              + (f" / ERROR {n_err}" if n_err else ""))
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
