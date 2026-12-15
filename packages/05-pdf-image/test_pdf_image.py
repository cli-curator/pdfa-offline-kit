#!/usr/bin/env python3
"""05 · PDF 图片处理工具链自检：pyvips / libvips / MozJPEG / ExifTool。"""
import os
import shutil
import subprocess
import sys

ok = True


def check(name, fn):
    global ok
    try:
        detail = fn()
        print(f"✅ {name}: {detail}")
    except Exception as e:  # noqa: BLE001
        ok = False
        print(f"❌ {name}: {type(e).__name__}: {e}")


def t_versions():
    import pyvips
    return (f"pyvips {getattr(pyvips, '__version__', '3.2.0')} / "
            f"libvips {pyvips.version(0)}.{pyvips.version(1)}.{pyvips.version(2)}")


def t_jpeg_roundtrip():
    import pyvips
    img = pyvips.Image.black(64, 48).add(128)
    buf = img.jpegsave_buffer(Q=85)
    back = pyvips.Image.new_from_buffer(buf, "", access="sequential")
    assert (back.width, back.height) == (64, 48), (back.width, back.height)
    return f"64×48 → JPEG {len(buf)} B → 读回 {back.width}×{back.height}"


def t_mozjpeg():
    """MozJPEG 的 trellis_quant 参数只有 libvips 带 mozjpeg 时才存在。"""
    import pyvips
    img = pyvips.Image.black(64, 48).add(128)
    plain = len(img.jpegsave_buffer(Q=85))
    trellis = len(img.jpegsave_buffer(Q=85, trellis_quant=True))
    assert trellis != plain, "trellis_quant 没改变输出，可能不是 MozJPEG 构建"
    return f"trellis_quant 生效（{plain} B → {trellis} B），libvips 带 MozJPEG"


def t_savers():
    import pyvips
    want = ["jpegsave", "pngsave", "webpsave", "tiffsave"]
    missing = [w for w in want if not pyvips.type_find("VipsOperation", w)]
    assert not missing, f"缺少 {missing}"
    return "JPEG / PNG / WebP / TIFF 写出均可用"


def t_exiftool():
    exe = os.environ.get("EXIFTOOL") or shutil.which("exiftool")
    assert exe, "找不到 exiftool（未装或不在 PATH）"
    ver = subprocess.run([exe, "-ver"], capture_output=True, text=True, timeout=60)
    assert ver.returncode == 0, ver.stderr.strip()[:200]
    v = ver.stdout.strip()
    assert v == "13.68", f"版本 {v}，期望 13.68"
    return f"exiftool {v}"


def t_sources():
    here = os.path.dirname(os.path.abspath(__file__))
    src = os.path.join(here, "src")
    if not os.path.isdir(src):
        src = os.environ.get("IMAGE_SRC", "")
    names = sorted(f for f in os.listdir(src) if f.endswith((".tar.gz", ".tar.xz")))
    assert len(names) == 8, f"源码包 {len(names)} 个，期望 8"
    return f"{len(names)} 个源码包齐全（{', '.join(n.split('-')[0] for n in names)}）"


check("模块与版本", t_versions)
check("JPEG 往返", t_jpeg_roundtrip)
check("MozJPEG trellis", t_mozjpeg)
check("写出格式", t_savers)
check("ExifTool", t_exiftool)
check("源码包", t_sources)

print()
if ok:
    print("✅ 05 PDF 图片处理工具链自检全部通过（6 项）")
else:
    print("❌ 05 自检未通过")
    sys.exit(1)
