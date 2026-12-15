# 05 · PDF 图片处理工具链（可选）

**给"要把 PDF 里的图片抽出来重压 / 读 EXIF / 转色彩空间"的场景用。只做 PDF/A 检查与转换可以跳过本包。**

| 项 | 说明 |
|---|---|
| 体积 | 约 93 MB（7 个 Python 包 + 1 个工具 + 8 个源码包） |
| 前置 | 01-python-runtime（本包装进它的 Python） |
| 装完得到 | `import pyvips`、`exiftool` 命令、`meson` / `ninja` / `cmake` 命令 |
| 系统依赖 | `perl`（ExifTool 用，Ubuntu 自带）；其余自带 |

## 包里有什么

| 部分 | 内容 | 说明 |
|---|---|---|
| `wheels/` | `pyvips 3.2.0`（sdist）+ `pyvips-binary 8.18.8`（内含预编译 libvips 8.18.8）、`cffi 2.1.1`、`pycparser 3.12`、`meson 1.12.1`、`ninja 1.13.2`、`cmake 4.5.1`、`setuptools`、`wheel` | 全离线安装，装进 01 的 Python |
| `tools/` | `Image-ExifTool-13.68.tar.gz` | 纯 Perl 脚本，解包即用，不需要编译 |
| `src/` | `libvips 8.19.0`、`MozJPEG 4.1.5`、`lcms2 2.17`、`libwebp 1.5.0`、`libtiff 4.7.0`、`libexif 0.6.25`、`libxml2 2.14.6`、`nasm 2.16.03` | 源码包，要自己编译时用；默认不编译 |

## 装完能做什么

```python
import pyvips
img = pyvips.Image.new_from_file("page.jpg")       # 抽出来的 PDF 图片
img.jpegsave("out.jpg", Q=85, trellis_quant=True)  # MozJPEG trellis 量化
```

```bash
exiftool -ver                                       # 13.68
exiftool -Exif:ColorSpace -ImageWidth page.jpg
```

## 已验证 / 未验证（不冒充）

- ✅ `pyvips 3.2.0` + 预编译 `libvips 8.18.8` 可导入、可 JPEG 往返、可写 PNG / WebP / TIFF。
- ✅ **预编译 libvips 带 MozJPEG**：`trellis_quant=True` 被接受且改变输出（64×48 灰度图 85 质量下 540 B → 345 B）。这条是自检里跑的，不是看文档写的。
- ✅ `exiftool -ver` 输出 `13.68`，免安装可跑。
- ⚠️ **`sharp_yuv` 参数在 8.18.8 预编译里不存在**（`jpegsave` 报 unsupported optional argument）。要用它得按下面从 `src/` 编译 8.19.0，并且 libwebp 也要带 sharpyuv 一起编。
- ⚠️ `src/` 里的 8 个源码包**没有编译**，只是原样放着；编译需要系统里有 `gcc`、`pkg-config` 和 `glib` / `libpng` / `cairo` / `pango` 的开发头文件（这些不在包里）。

## 校验值

与官方发布逐个核对过 sha256（PyPI 上的 wheel 直接取自 PyPI，ExifTool 与 MozJPEG 与官方校验页一致）；完整清单见仓库 `manifest.json` 的 `packages[].components`。

## 从源码编译（可选）

```bash
cd /opt/image-src
# MozJPEG（trellis / sharp_yuv 的 JPEG 后端）
tar -xzf mozjpeg-4.1.5.tar.gz && cd mozjpeg-4.1.5 && mkdir b && cd b
cmake -DCMAKE_INSTALL_PREFIX=$HOME/.local/mozjpeg .. && make -j && make install

# libvips 8.19.0（要链接上面的 MozJPEG 才带 trellis）
tar -xzf libvips-8.19.0.tar.gz && cd libvips-8.19.0
meson setup b --prefix=$HOME/.local -Djpeg=enabled
meson compile -C b && meson install -C b
```

`meson` / `ninja` / `cmake` 已经装进 01 的 Python（在 `$PREFIX/py312/python/bin`），直接可用。
