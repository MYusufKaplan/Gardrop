#!/usr/bin/env python3
"""Frame raw emulator/simulator captures into Warm Atelier store images.

Usage:
    python3 tools/frame_screenshots.py \
        --ios-raw /path/to/ios_raw \
        --android-raw /path/to/android_raw \
        --out build/store_screenshots

Expected raw files:
    <ios_raw>/<en|tr>/01-wardrobe.png ... 05-stats.png
    <android_raw>/<en|tr>/01-wardrobe.png ... 05-stats.png

Outputs (all flattened RGB JPEG, zero alpha, zero prices/subscriptions/Plus/Credit):
    <out>/ios/en-US/01-wardrobe.jpg ... 05-stats.jpg         (1320x2868)
    <out>/ios/tr/01-wardrobe.jpg ... 05-stats.jpg            (1320x2868)
    <out>/play/en-US/phoneScreenshots/01-wardrobe.jpg ...    (1080x1920)
    <out>/play/en-US/featureGraphic.jpg                      (1024x500)
    <out>/play/tr-TR/phoneScreenshots/01-wardrobe.jpg ...    (1080x1920)
    <out>/play/tr-TR/featureGraphic.jpg                      (1024x500)
"""
import argparse
import html
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS_DIR = REPO_ROOT / "tools" / "fonts"

CHROME_CANDIDATES = [
    "/usr/bin/google-chrome",
    "/usr/bin/google-chrome-stable",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
]

# Warm Atelier palette tokens
PALETTE = {
    "ivory": "#FAF9F7",
    "ivory_warm": "#F3EFE9",
    "stone": "#EDEBE8",
    "stone_deep": "#E2DCD3",
    "border": "#E6E2DA",
    "espresso": "#1F1B18",
    "espresso_deep": "#141210",
    "espresso_mid": "#2A2420",
    "ink": "#201C19",
    "muted": "#6E655E",
    "terracotta": "#B5654D",
    "gold": "#A68A5B",
    "gold_soft": "#C9B38C",
    "cream_text": "#F6F2EC",
    "cream_muted": "#BFB5AA",
}

SLIDE_ORDER = [
    "01-wardrobe",
    "02-stylist",
    "03-outfits",
    "04-evaluate",
    "05-stats",
]

# Feature-only copy: ZERO pricing, ZERO subscriptions, ZERO "Plus"/"Premium"/"Credit".
SLIDES = {
    "01-wardrobe": {
        "theme": "light",
        "en": ("YOUR DIGITAL CLOSET", "Every piece, calm<br>&amp; <em>always ready</em>"),
        "tr": ("DİJİTAL DOLABIN", "Tüm parçaların sakin<br>&amp; <em>her an hazır</em>"),
    },
    "02-stylist": {
        "theme": "espresso",
        "en": ("DAILY STYLING", "Ready outfits for<br><em>today’s weather</em>"),
        "tr": ("GÜNLÜK STİL", "Bugünün havasına<br><em>hazır kombinler</em>"),
    },
    "03-outfits": {
        "theme": "stone",
        "en": ("MANNEQUIN LOOKBOOK", "See full looks<br><em>before you dress</em>"),
        "tr": ("MANKEN GÖRÜNÜMÜ", "Giyinmeden önce<br><em>üzerinde gör</em>"),
    },
    "04-evaluate": {
        "theme": "terracotta_light",
        "en": ("WARDROBE FIT CHECK", "Honest advice<br><em>before you buy</em>"),
        "tr": ("ALIŞVERİŞ REHBERİ", "Almadan önce<br><em>dürüst fikir</em>"),
    },
    "05-stats": {
        "theme": "light",
        "en": ("COLOR &amp; ARCHIVE", "Know your palette<br>&amp; <em>most-worn gems</em>"),
        "tr": ("RENK &amp; ARŞİV", "Renk paletini &amp;<br><em>favorilerini keşfet</em>"),
    },
}

FEATURE_COPY = {
    "en": ("RUELLA", "Rediscover<br><em>your wardrobe.</em>"),
    "tr": ("RUELLA", "Dolabını<br><em>yeniden keşfet.</em>"),
}

IOS_DIR_MAP = {"en": "en-US", "tr": "tr"}
PLAY_DIR_MAP = {"en": "en-US", "tr": "tr-TR"}


def find_chrome() -> str:
    for c in CHROME_CANDIDATES:
        if os.path.exists(c):
            return c
    which = shutil.which("google-chrome") or shutil.which("chromium")
    if which:
        return which
    sys.exit("Google Chrome not found.")


def font_face_css() -> str:
    pf = (FONTS_DIR / "PlayfairDisplay-Variable.ttf").resolve().as_uri()
    pfi = (FONTS_DIR / "PlayfairDisplay-Italic-Variable.ttf").resolve().as_uri()
    pj = (FONTS_DIR / "PlusJakartaSans-Variable.ttf").resolve().as_uri()
    return f"""
@font-face {{
  font-family: 'Playfair Atelier';
  src: url('{pf}') format('truetype');
  font-weight: 400 800;
  font-style: normal;
}}
@font-face {{
  font-family: 'Playfair Atelier';
  src: url('{pfi}') format('truetype');
  font-weight: 400 800;
  font-style: italic;
}}
@font-face {{
  font-family: 'Jakarta Atelier';
  src: url('{pj}') format('truetype');
  font-weight: 400 800;
  font-style: normal;
}}
"""


def theme_styles(theme: str):
    if theme == "espresso":
        return {
            "bg": (
                f"radial-gradient(ellipse 90% 45% at 50% 0%, rgba(181,101,77,0.22) 0%, transparent 65%),"
                f"linear-gradient(180deg, {PALETTE['espresso_mid']} 0%, {PALETTE['espresso']} 55%, {PALETTE['espresso_deep']} 100%)"
            ),
            "eyebrow": PALETTE["gold_soft"],
            "rule": PALETTE["terracotta"],
            "headline": PALETTE["cream_text"],
            "em": PALETTE["gold_soft"],
            "shadow": "0 38px 90px rgba(0,0,0,0.52), 0 10px 26px rgba(0,0,0,0.34)",
            "bezel_border": "1px solid rgba(201,179,140,0.24)",
            "bezel_bg": "#11100E",
        }
    if theme == "stone":
        return {
            "bg": (
                f"radial-gradient(ellipse 85% 40% at 50% 100%, rgba(166,138,91,0.12) 0%, transparent 70%),"
                f"linear-gradient(180deg, {PALETTE['stone']} 0%, #F4F1EC 55%, {PALETTE['ivory']} 100%)"
            ),
            "eyebrow": PALETTE["gold"],
            "rule": PALETTE["terracotta"],
            "headline": PALETTE["ink"],
            "em": PALETTE["terracotta"],
            "shadow": "0 34px 76px rgba(31,27,24,0.20), 0 8px 22px rgba(31,27,24,0.10)",
            "bezel_border": "1px solid rgba(31,27,24,0.14)",
            "bezel_bg": "#1E1A17",
        }
    if theme == "terracotta_light":
        return {
            "bg": (
                f"radial-gradient(ellipse 80% 42% at 50% 8%, rgba(181,101,77,0.14) 0%, transparent 65%),"
                f"linear-gradient(180deg, #F6EEE8 0%, {PALETTE['ivory']} 58%, #FFFFFF 100%)"
            ),
            "eyebrow": PALETTE["terracotta"],
            "rule": PALETTE["gold"],
            "headline": PALETTE["ink"],
            "em": PALETTE["terracotta"],
            "shadow": "0 34px 76px rgba(31,27,24,0.20), 0 8px 22px rgba(31,27,24,0.10)",
            "bezel_border": "1px solid rgba(31,27,24,0.14)",
            "bezel_bg": "#1E1A17",
        }
    return {
        "bg": (
            f"radial-gradient(ellipse 85% 42% at 50% 0%, rgba(166,138,91,0.11) 0%, transparent 65%),"
            f"linear-gradient(180deg, {PALETTE['ivory_warm']} 0%, {PALETTE['ivory']} 55%, #FFFFFF 100%)"
        ),
        "eyebrow": PALETTE["gold"],
        "rule": PALETTE["terracotta"],
        "headline": PALETTE["ink"],
        "em": PALETTE["terracotta"],
        "shadow": "0 34px 76px rgba(31,27,24,0.18), 0 8px 22px rgba(31,27,24,0.09)",
        "bezel_border": "1px solid rgba(31,27,24,0.12)",
        "bezel_bg": "#1E1A17",
    }


def ios_device(src_uri: str, height: int, st: dict, extra_style: str = "") -> str:
    width = round(height * 1320 / 2868)
    bezel = max(10, round(height * 0.011))
    radius = round(height * 0.068)
    return (
        f'<div style="width:{width}px;height:{height}px;padding:{bezel}px;box-sizing:content-box;'
        f'background:{st["bezel_bg"]};border-radius:{radius + bezel}px;'
        f'border:{st["bezel_border"]};box-shadow:{st["shadow"]};{extra_style}">'
        f'<img src="{src_uri}" style="width:{width}px;height:{height}px;border-radius:{radius}px;display:block;object-fit:cover;">'
        f'</div>'
    )


def android_device(src_uri: str, width: int, aspect_w: int, aspect_h: int, st: dict, extra_style: str = "") -> str:
    height = round(width * aspect_h / aspect_w)
    bezel = max(8, round(width * 0.022))
    radius = round(width * 0.062)
    return (
        f'<div style="width:{width}px;height:{height}px;padding:{bezel}px;box-sizing:content-box;'
        f'background:{st["bezel_bg"]};border-radius:{radius + bezel}px;'
        f'border:{st["bezel_border"]};box-shadow:{st["shadow"]};{extra_style}">'
        f'<img src="{src_uri}" style="width:{width}px;height:{height}px;border-radius:{radius}px;display:block;object-fit:cover;object-position:top center;">'
        f'</div>'
    )


def page_shell(w: int, h: int, bg: str, body: str) -> str:
    return f"""<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
{font_face_css()}
* {{ box-sizing: border-box; }}
html, body {{
  margin: 0; padding: 0; width: {w}px; height: {h}px; overflow: hidden;
}}
body {{
  background: {bg};
  font-family: 'Jakarta Atelier', sans-serif;
  -webkit-font-smoothing: antialiased;
  position: relative;
}}
.eyebrow {{
  font-family: 'Jakarta Atelier', sans-serif;
  font-weight: 600;
  letter-spacing: 0.22em;
  text-transform: uppercase;
}}
.headline {{
  font-family: 'Playfair Atelier', serif;
  font-weight: 500;
  letter-spacing: -0.02em;
  line-height: 1.07;
}}
.headline em {{
  font-family: 'Playfair Atelier', serif;
  font-style: italic;
  font-weight: 500;
}}
</style>
</head>
<body>
{body}
</body>
</html>"""


def render_ios_slide(raw_path: pathlib.Path, eyebrow: str, headline_html: str, theme: str) -> str:
    st = theme_styles(theme)
    body = f"""
<div style="position:absolute;left:92px;right:92px;top:116px;text-align:center;">
  <div class="eyebrow" style="font-size:26px;color:{st['eyebrow']};">{eyebrow}</div>
  <div style="width:68px;height:3px;background:{st['rule']};margin:24px auto 26px auto;border-radius:2px;"></div>
  <div class="headline" style="font-size:96px;color:{st['headline']};">
    {headline_html.replace('<em>', f'<em style="color:{st["em"]};">')}
  </div>
</div>
<div style="position:absolute;left:50%;top:510px;transform:translateX(-50%);">
  {ios_device(raw_path.resolve().as_uri(), 2270, st)}
</div>
"""
    return page_shell(1320, 2868, st["bg"], body)


def render_play_slide(raw_path: pathlib.Path, eyebrow: str, headline_html: str, theme: str) -> str:
    st = theme_styles(theme)
    with Image.open(raw_path) as im:
        aw, ah = im.size
    # Show crisp top-aligned frame so the entire top header & main hero content shine without tiny phone bezels.
    phone_w = 640
    body = f"""
<div style="position:absolute;left:68px;right:68px;top:86px;text-align:center;">
  <div class="eyebrow" style="font-size:19px;color:{st['eyebrow']};">{eyebrow}</div>
  <div style="width:52px;height:2.5px;background:{st['rule']};margin:16px auto 18px auto;border-radius:2px;"></div>
  <div class="headline" style="font-size:70px;color:{st['headline']};">
    {headline_html.replace('<em>', f'<em style="color:{st["em"]};">')}
  </div>
</div>
<div style="position:absolute;left:50%;top:370px;transform:translateX(-50%);">
  {android_device(raw_path.resolve().as_uri(), phone_w, aw, ah, st)}
</div>
"""
    return page_shell(1080, 1920, st["bg"], body)


def render_feature_graphic(lang: str, left_raw: pathlib.Path, right_raw: pathlib.Path) -> str:
    st = theme_styles("espresso")
    wordmark, headline_html = FEATURE_COPY[lang]
    with Image.open(left_raw) as im:
        lw, lh = im.size
    with Image.open(right_raw) as im:
        rw, rh = im.size
    bg = (
        f"radial-gradient(circle at 78% 52%, rgba(181,101,77,0.28) 0%, transparent 48%),"
        f"radial-gradient(circle at 18% 15%, rgba(166,138,91,0.16) 0%, transparent 45%),"
        f"linear-gradient(135deg, {PALETTE['espresso_deep']} 0%, {PALETTE['espresso']} 58%, {PALETTE['espresso_mid']} 100%)"
    )
    body = f"""
<div style="position:absolute;left:62px;top:0;bottom:0;width:450px;display:flex;flex-direction:column;justify-content:center;">
  <div class="eyebrow" style="font-size:16px;color:{PALETTE['gold_soft']};letter-spacing:0.32em;">{html.escape(wordmark)}</div>
  <div style="width:44px;height:2px;background:{PALETTE['terracotta']};margin:16px 0 18px 0;"></div>
  <div class="headline" style="font-size:52px;color:{PALETTE['cream_text']};line-height:1.06;">
    {headline_html.replace('<em>', f'<em style="color:{PALETTE["gold_soft"]};">')}
  </div>
</div>
<div style="position:absolute;left:546px;top:52px;transform:rotate(-6deg);">
  {android_device(left_raw.resolve().as_uri(), 202, lw, lh, st)}
</div>
<div style="position:absolute;left:744px;top:88px;transform:rotate(5deg);">
  {android_device(right_raw.resolve().as_uri(), 202, rw, rh, st)}
</div>
"""
    return page_shell(1024, 500, bg, body)


def render_ios_header(left_raw: pathlib.Path, center_raw: pathlib.Path, right_raw: pathlib.Path) -> str:
    """21:9 App Store product page header (3840x1646 RGB PNG, no alpha, no text)."""
    st = theme_styles("espresso")
    # Flat Espresso Ink top edge sits cleanly under the Dynamic Island; phones stay inside the middle ~55%.
    bg = (
        f"radial-gradient(circle at 50% 60%, rgba(181,101,77,0.24) 0%, rgba(166,138,91,0.10) 28%, transparent 56%),"
        f"linear-gradient(180deg, {PALETTE['espresso']} 0%, {PALETTE['espresso']} 30%, {PALETTE['espresso_deep']} 100%)"
    )
    body = f"""
<div style="position:absolute;left:50%;top:330px;transform:translateX(-50%) translateX(-760px) rotate(-6deg);">
  {ios_device(left_raw.resolve().as_uri(), 1250, st)}
</div>
<div style="position:absolute;left:50%;top:330px;transform:translateX(-50%) translateX(760px) rotate(6deg);">
  {ios_device(right_raw.resolve().as_uri(), 1250, st)}
</div>
<div style="position:absolute;left:50%;top:180px;transform:translateX(-50%);">
  {ios_device(center_raw.resolve().as_uri(), 1500, st)}
</div>
"""
    return page_shell(3840, 1646, bg, body)


def render_ios_search(lang: str, left_raw: pathlib.Path, right_raw: pathlib.Path) -> str:
    """App Store search results creative asset (3840x2560 RGB JPEG, no alpha)."""
    st = theme_styles("espresso")
    wordmark, headline_html = FEATURE_COPY[lang]
    bg = (
        f"radial-gradient(circle at 76% 52%, rgba(181,101,77,0.26) 0%, transparent 48%),"
        f"radial-gradient(circle at 18% 20%, rgba(166,138,91,0.14) 0%, transparent 44%),"
        f"linear-gradient(135deg, {PALETTE['espresso_deep']} 0%, {PALETTE['espresso']} 56%, {PALETTE['espresso_mid']} 100%)"
    )
    body = f"""
<div style="position:absolute;left:240px;top:0;bottom:0;width:1720px;display:flex;flex-direction:column;justify-content:center;">
  <div class="eyebrow" style="font-size:52px;color:{PALETTE['gold_soft']};letter-spacing:0.32em;">{html.escape(wordmark)}</div>
  <div style="width:120px;height:6px;background:{PALETTE['terracotta']};margin:44px 0 50px 0;border-radius:3px;"></div>
  <div class="headline" style="font-size:230px;color:{PALETTE['cream_text']};line-height:1.04;">
    {headline_html.replace('<em>', f'<em style="color:{PALETTE["gold_soft"]};">')}
  </div>
</div>
<div style="position:absolute;left:2080px;top:320px;transform:rotate(-5deg);">
  {ios_device(left_raw.resolve().as_uri(), 2040, st)}
</div>
<div style="position:absolute;left:2860px;top:460px;transform:rotate(5deg);">
  {ios_device(right_raw.resolve().as_uri(), 2040, st)}
</div>
"""
    return page_shell(3840, 2560, bg, body)


def render_html_to_jpg(chrome: str, html_text: str, w: int, h: int, out: pathlib.Path, workdir: pathlib.Path) -> None:
    render_html_to_image(chrome, html_text, w, h, out, workdir, fmt="JPEG")


def render_html_to_image(
    chrome: str,
    html_text: str,
    w: int,
    h: int,
    out: pathlib.Path,
    workdir: pathlib.Path,
    fmt: str = "JPEG",
) -> None:
    src = workdir / f"{out.parent.name}-{out.stem}.html"
    png = src.with_suffix(".png")
    src.write_text(html_text, encoding="utf-8")
    cmd = [
        chrome,
        "--headless=new",
        "--disable-gpu",
        "--no-sandbox",
        "--hide-scrollbars",
        "--force-device-scale-factor=1",
        "--allow-file-access-from-files",
        f"--window-size={w},{h}",
        f"--screenshot={png}",
        src.as_uri(),
    ]
    for attempt in (1, 2):
        png.unlink(missing_ok=True)
        run = subprocess.run(cmd, capture_output=True, text=True)
        if run.returncode == 0 and png.exists():
            break
        if attempt == 2:
            sys.exit(f"Chrome failed on {src.name} ({run.returncode}):\n{run.stderr[-1500:]}")
    out.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(png) as im:
        rgb = im.convert("RGB")
        if rgb.size != (w, h):
            rgb = rgb.resize((w, h), Image.Resampling.LANCZOS)
        if fmt.upper() == "PNG":
            rgb.save(out, format="PNG", optimize=True)
        else:
            quality = 92 if w >= 3000 else 93
            rgb.save(out, format="JPEG", quality=quality, subsampling=0, optimize=True)
    with Image.open(out) as check:
        if check.size != (w, h) or check.mode != "RGB":
            sys.exit(f"Validation failed for {out}: size={check.size}, mode={check.mode}")
    print(f"OK  {out}  {w}x{h} RGB {fmt.upper()}")


def export_play_icon(out_path: pathlib.Path) -> None:
    src_icon = REPO_ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset" / "Icon-App-1024x1024@1x.png"
    if not src_icon.exists():
        sys.exit(f"Missing app icon source: {src_icon}")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(src_icon) as im:
        rgb = im.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
        rgb.save(out_path, format="PNG", optimize=True)
    size_bytes = out_path.stat().st_size
    if size_bytes >= 1024 * 1024:
        sys.exit(f"Play icon exceeds 1 MB: {out_path} ({size_bytes} bytes)")
    with Image.open(out_path) as check:
        if check.size != (512, 512) or check.mode != "RGB":
            sys.exit(f"Play icon validation failed: {out_path} size={check.size} mode={check.mode}")
    print(f"OK  {out_path}  512x512 RGB PNG ({size_bytes} bytes)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--ios-raw", required=True, type=pathlib.Path)
    parser.add_argument("--android-raw", required=True, type=pathlib.Path)
    parser.add_argument("--out", required=True, type=pathlib.Path)
    args = parser.parse_args()

    chrome = find_chrome()
    for sub in ("ios", "play", "creative"):
        shutil.rmtree(args.out / sub, ignore_errors=True)

    with tempfile.TemporaryDirectory() as work_str:
        work = pathlib.Path(work_str)
        for lang in ("en", "tr"):
            ios_lang_dir = args.ios_raw / lang
            android_lang_dir = args.android_raw / lang
            if ios_lang_dir.is_dir():
                for key in SLIDE_ORDER:
                    raw = ios_lang_dir / f"{key}.png"
                    if not raw.exists():
                        sys.exit(f"Missing iOS raw capture: {raw}")
                    meta = SLIDES[key]
                    eyebrow, headline = meta[lang]
                    out = args.out / "ios" / IOS_DIR_MAP[lang] / f"{key}.jpg"
                    render_html_to_jpg(
                        chrome,
                        render_ios_slide(raw, eyebrow, headline, meta["theme"]),
                        1320,
                        2868,
                        out,
                        work,
                    )
                render_html_to_image(
                    chrome,
                    render_ios_header(
                        ios_lang_dir / "02-stylist.png",
                        ios_lang_dir / "01-wardrobe.png",
                        ios_lang_dir / "03-outfits.png",
                    ),
                    3840,
                    1646,
                    args.out / "creative" / f"header-{lang}.png",
                    work,
                    fmt="PNG",
                )
                render_html_to_image(
                    chrome,
                    render_ios_search(
                        lang,
                        ios_lang_dir / "01-wardrobe.png",
                        ios_lang_dir / "03-outfits.png",
                    ),
                    3840,
                    2560,
                    args.out / "creative" / f"search-results-{lang}.jpg",
                    work,
                    fmt="JPEG",
                )
            if android_lang_dir.is_dir():
                play_dir = args.out / "play" / PLAY_DIR_MAP[lang]
                for key in SLIDE_ORDER:
                    raw = android_lang_dir / f"{key}.png"
                    if not raw.exists():
                        sys.exit(f"Missing Android raw capture: {raw}")
                    meta = SLIDES[key]
                    eyebrow, headline = meta[lang]
                    out = play_dir / "phoneScreenshots" / f"{key}.jpg"
                    render_html_to_jpg(
                        chrome,
                        render_play_slide(raw, eyebrow, headline, meta["theme"]),
                        1080,
                        1920,
                        out,
                        work,
                    )
                fg_out = play_dir / "featureGraphic.jpg"
                render_html_to_jpg(
                    chrome,
                    render_feature_graphic(
                        lang,
                        android_lang_dir / "01-wardrobe.png",
                        android_lang_dir / "03-outfits.png",
                    ),
                    1024,
                    500,
                    fg_out,
                    work,
                )
                export_play_icon(play_dir / "icon.png")


if __name__ == "__main__":
    main()
