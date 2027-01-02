#!/usr/bin/env python3
"""Deterministic editorial content renderer for Ruella marketing.

Zero Vertex AI / Gemini API calls. Copy is authored inside the input JSON plan
(via the user's Gemini subscription), and imagery comes from Nano Banana
generated files placed in --assets or existing repo screenshots.

Usage:
    python3 tools/marketing/render_factory.py \
        --plan tools/marketing/week_sample.json \
        --assets build/marketing/weeks/sample-week/assets \
        --out build/marketing/weeks/sample-week/out \
        [--only all|pins|carousels|reels]
"""
from __future__ import annotations

import argparse
import html
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
from typing import Any

from PIL import Image

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
FONTS_DIR = REPO_ROOT / "tools" / "fonts"

CHROME_CANDIDATES = [
    "/usr/bin/google-chrome",
    "/usr/bin/google-chrome-stable",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
]

THEMES: dict[str, dict[str, str]] = {
    "light": {
        "bg": "#FAF8F4",
        "bg_alt": "#F2EEE7",
        "well": "#ECE7DE",
        "ink": "#1A1918",
        "muted": "#6C665E",
        "border": "#E2DDD3",
        "accent": "#B5654D",
        "accent_soft": "rgba(181, 101, 77, 0.12)",
        "gold": "#A68A5B",
        "chip_bg": "#FFFFFF",
    },
    "stone": {
        "bg": "#EDEBE8",
        "bg_alt": "#E3DFD8",
        "well": "#FAF8F4",
        "ink": "#1A1918",
        "muted": "#665F58",
        "border": "#D8D2C8",
        "accent": "#B5654D",
        "accent_soft": "rgba(181, 101, 77, 0.13)",
        "gold": "#9A7E4F",
        "chip_bg": "#FAF8F4",
    },
    "espresso": {
        "bg": "#1A1918",
        "bg_alt": "#24211E",
        "well": "#2A2622",
        "ink": "#F6F2EC",
        "muted": "#B8B2A8",
        "border": "#3A342E",
        "accent": "#D4846A",
        "accent_soft": "rgba(212, 132, 106, 0.16)",
        "gold": "#C2A679",
        "chip_bg": "#24211E",
    },
}

_SAFE_INLINE_RE = re.compile(r"&lt;(/?em|br\s*/?)&gt;", re.IGNORECASE)


def safe_rich_text(value: str) -> str:
    """Escape HTML while keeping explicit <em>, </em>, and <br> formatting tags."""
    escaped = html.escape(str(value or ""), quote=True)
    return _SAFE_INLINE_RE.sub(lambda m: f"<{m.group(1).lower()}>", escaped)


def find_chrome() -> str:
    for c in CHROME_CANDIDATES:
        if os.path.exists(c):
            return c
    which = shutil.which("google-chrome") or shutil.which("chromium")
    if which:
        return which
    raise SystemExit("Google Chrome not found.")


def find_ffmpeg() -> str:
    path = shutil.which("ffmpeg")
    if not path:
        raise SystemExit("ffmpeg not found in PATH.")
    return path


def resolve_asset(ref: str | None, assets_dir: pathlib.Path) -> pathlib.Path | None:
    if not ref:
        return None
    p = pathlib.Path(ref)
    if p.is_absolute() and p.exists():
        return p
    cand = assets_dir / ref
    if cand.exists():
        return cand
    repo_cand = REPO_ROOT / ref
    if repo_cand.exists():
        return repo_cand
    raise FileNotFoundError(f"Asset not found: {ref} (checked {cand} and {repo_cand})")


def theme_tokens(name: str | None) -> dict[str, str]:
    return THEMES.get((name or "light").lower(), THEMES["light"])


def font_face_css() -> str:
    pf = (FONTS_DIR / "PlayfairDisplay-Variable.ttf").resolve().as_uri()
    pfi = (FONTS_DIR / "PlayfairDisplay-Italic-Variable.ttf").resolve().as_uri()
    pj = (FONTS_DIR / "PlusJakartaSans-Variable.ttf").resolve().as_uri()
    return f"""
@font-face {{
  font-family: 'Playfair Display';
  src: url('{pf}') format('truetype');
  font-weight: 400 800;
  font-style: normal;
}}
@font-face {{
  font-family: 'Playfair Display';
  src: url('{pfi}') format('truetype');
  font-weight: 400 800;
  font-style: italic;
}}
@font-face {{
  font-family: 'Plus Jakarta Sans';
  src: url('{pj}') format('truetype');
  font-weight: 300 800;
  font-style: normal;
}}
"""


def base_css(t: dict[str, str], w: int, h: int) -> str:
    return f"""
{font_face_css()}
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
html, body {{
  width: {w}px;
  height: {h}px;
  overflow: hidden;
  background: {t['bg']};
  color: {t['ink']};
  font-family: 'Plus Jakarta Sans', sans-serif;
  -webkit-font-smoothing: antialiased;
}}
.eyebrow {{
  font-size: 15px;
  font-weight: 600;
  letter-spacing: 0.2em;
  text-transform: uppercase;
  color: {t['accent']};
}}
.serif {{
  font-family: 'Playfair Display', Georgia, serif;
  font-weight: 600;
  letter-spacing: -0.025em;
  line-height: 1.08;
}}
.serif em {{
  font-style: italic;
  font-weight: 500;
  color: {t['accent']};
}}
.rule {{
  width: 100%;
  height: 1px;
  background: {t['border']};
}}
.footer {{
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-top: 22px;
  border-top: 1px solid {t['border']};
  margin-top: auto;
}}
.footer-brand {{
  display: flex;
  align-items: center;
  gap: 7px;
  font-family: 'Playfair Display', Georgia, serif;
  font-size: 20px;
  font-weight: 600;
  letter-spacing: 0.14em;
  color: {t['ink']};
}}
.footer-mark {{
  width: 30px;
  height: 30px;
  object-fit: contain;
  display: block;
}}
.footer-dot {{
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: {t['accent']};
}}
.footer-meta {{
  font-size: 16px;
  font-weight: 500;
  letter-spacing: 0.06em;
  color: {t['muted']};
}}
"""


def monogram_uri(theme_name: str | None) -> str:
    is_dark = (theme_name or "light").lower() == "espresso"
    filename = "ruella_monogram_transparent.png" if is_dark else "ruella_monogram_ink_transparent.png"
    p = REPO_ROOT / "assets" / "branding" / filename
    return p.resolve().as_uri() if p.exists() else ""


def render_footer(meta: str = "ruella.app", theme_name: str = "light") -> str:
    uri = monogram_uri(theme_name)
    mark = f'<img class="footer-mark" src="{uri}" alt="">' if uri else '<span class="footer-dot"></span>'
    return f"""
<div class="footer">
  <div class="footer-brand">{mark}<span>RUELLA</span></div>
  <div class="footer-meta">{html.escape(meta)}</div>
</div>
"""


def render_html_file(
    chrome: str,
    html_text: str,
    w: int,
    h: int,
    out_path: pathlib.Path,
    workdir: pathlib.Path,
    fmt: str = "JPEG",
) -> None:
    safe_name = re.sub(r"[^a-zA-Z0-9_-]+", "-", f"{out_path.parent.name}-{out_path.stem}")
    src = workdir / f"{safe_name}.html"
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
            raise RuntimeError(
                f"Chrome failed on {src.name} ({run.returncode}):\n{run.stderr[-1200:]}"
            )
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(png) as im:
        rgb = im.convert("RGB")
        if rgb.size != (w, h):
            rgb = rgb.resize((w, h), Image.Resampling.LANCZOS)
        if fmt.upper() == "PNG":
            rgb.save(out_path, format="PNG", optimize=True)
        else:
            rgb.save(out_path, format="JPEG", quality=93, subsampling=0, optimize=True)
    with Image.open(out_path) as check:
        if check.size != (w, h) or check.mode != "RGB":
            raise RuntimeError(
                f"Image validation failed for {out_path}: {check.size} {check.mode}"
            )


# ─── Pinterest Pins (1000 x 1500, 2:3) ───

def build_pin_html(pin: dict[str, Any], assets_dir: pathlib.Path) -> str:
    t = theme_tokens(pin.get("theme", "light"))
    layout = pin.get("layout", "editorial_lookbook")
    eyebrow = safe_rich_text(pin.get("eyebrow", "RUELLA"))
    headline = safe_rich_text(pin.get("headline", ""))
    caption = safe_rich_text(pin.get("caption", ""))
    footer_meta = pin.get("footer", "ruella.app")
    hero = resolve_asset(pin.get("image"), assets_dir)
    hero_uri = hero.resolve().as_uri() if hero else ""

    hero_fit = html.escape(pin.get("image_fit", "contain"))
    hero_bg = html.escape(pin.get("image_bg", t["well"]))
    if layout == "editorial_lookbook":
        swatches = pin.get("swatches", [])[:5]
        swatch_html = "".join(
            f"""
            <div style="display:flex;align-items:center;gap:10px;padding:10px 14px;background:{t['chip_bg']};border:1px solid {t['border']};border-radius:6px;">
              <span style="width:18px;height:18px;border-radius:4px;background:{html.escape(s.get('hex','#C9B38C'))};border:1px solid rgba(0,0,0,0.08);display:inline-block;flex-shrink:0;"></span>
              <span style="font-size:16px;font-weight:500;color:{t['ink']};">{html.escape(s.get('name',''))}</span>
            </div>"""
            for s in swatches
        )
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1000, 1500)}
.page {{ width:1000px; height:1500px; padding:62px 58px 46px; display:flex; flex-direction:column; }}
.hero-frame {{
  width:100%; height:840px; border-radius:10px; overflow:hidden;
  background:{hero_bg}; border:1px solid {t['border']};
  margin-top:32px; display:flex; align-items:center; justify-content:center;
}}
.hero-frame img {{ width:100%; height:100%; object-fit:{hero_fit}; }}
.swatches {{ display:flex; flex-wrap:wrap; gap:10px; margin-top:24px; }}
.caption {{ margin-top:18px; font-size:21px; line-height:1.45; color:{t['muted']}; }}
</style></head><body><div class="page">
  <div class="eyebrow">{eyebrow}</div>
  <h1 class="serif" style="font-size:66px;margin-top:16px;">{headline}</h1>
  <div class="hero-frame"><img src="{hero_uri}" alt=""></div>
  {f'<div class="swatches">{swatch_html}</div>' if swatch_html else ''}
  {f'<p class="caption">{caption}</p>' if caption else ''}
  {render_footer(footer_meta, pin.get("theme", "light"))}
</div></body></html>"""

    if layout == "capsule_grid":
        callouts = pin.get("callouts", [])[:3]
        callout_html = "".join(
            f"""
            <div style="flex:1;padding:18px 18px;background:{t['chip_bg']};border:1px solid {t['border']};border-radius:8px;display:flex;flex-direction:column;gap:6px;">
              <span style="font-size:13px;font-weight:700;letter-spacing:0.18em;color:{t['accent']};">{i:02d}</span>
              <span style="font-size:20px;font-weight:600;color:{t['ink']};line-height:1.25;">{safe_rich_text(c.get('title',''))}</span>
              <span style="font-size:16px;color:{t['muted']};line-height:1.35;">{safe_rich_text(c.get('body',''))}</span>
            </div>"""
            for i, c in enumerate(callouts, start=1)
        )
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1000, 1500)}
.page {{ width:1000px; height:1500px; padding:62px 58px 46px; display:flex; flex-direction:column; }}
.hero-frame {{
  width:100%; height:780px; border-radius:10px; overflow:hidden;
  background:{hero_bg}; border:1px solid {t['border']}; margin-top:28px;
  display:flex; align-items:center; justify-content:center;
}}
.hero-frame img {{ width:100%; height:100%; object-fit:{hero_fit}; }}
.grid {{ display:flex; gap:14px; margin-top:22px; }}
.sub {{ margin-top:14px; font-size:21px; line-height:1.45; color:{t['muted']}; }}
</style></head><body><div class="page">
  <div class="eyebrow">{eyebrow}</div>
  <h1 class="serif" style="font-size:64px;margin-top:16px;">{headline}</h1>
  {f'<p class="sub">{caption}</p>' if caption else ''}
  <div class="hero-frame"><img src="{hero_uri}" alt=""></div>
  {f'<div class="grid">{callout_html}</div>' if callout_html else ''}
  {render_footer(footer_meta, pin.get("theme", "light"))}
</div></body></html>"""

    # fit_check_poster (Matte Espresso Fitting-Room Check style)
    score = html.escape(str(pin.get("score", "87/100")))
    badge = safe_rich_text(pin.get("badge", "+6 OUTFITS"))
    quote = safe_rich_text(pin.get("quote", caption))
    poll_left = html.escape(pin.get("poll_left", "Buy"))
    poll_right = html.escape(pin.get("poll_right", "Pass"))
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1000, 1500)}
.page {{ width:1000px; height:1500px; padding:62px 58px 46px; display:flex; flex-direction:column; }}
.top-row {{ display:flex; align-items:center; justify-content:space-between; }}
.stamp {{
  padding:8px 16px; border:1.5px solid {t['accent']}; border-radius:6px;
  font-family:'Playfair Display',Georgia,serif; font-size:26px; font-weight:600;
  color:{t['ink']}; letter-spacing:0.04em;
}}
.hero-frame {{
  width:100%; height:670px; border-radius:10px; overflow:hidden;
  background:{t['well']}; border:1px solid {t['border']};
  margin-top:30px; padding:26px; display:flex; align-items:center; justify-content:center;
}}
.hero-frame img {{ max-width:100%; max-height:100%; width:auto; height:100%; object-fit:contain; border-radius:8px; box-shadow:0 18px 40px rgba(0,0,0,0.28); }}
.verdict-row {{ display:flex; align-items:center; justify-content:space-between; gap:16px; margin-top:30px; }}
.badge {{
  padding:9px 16px; border-radius:6px; background:{t['accent_soft']};
  border:1px solid {t['accent']}; font-size:16px; font-weight:700;
  letter-spacing:0.12em; color:{t['accent']}; white-space:nowrap;
}}
.quote {{
  margin-top:20px; padding-left:20px; border-left:2px solid {t['accent']};
  font-size:24px; line-height:1.48; color:{t['muted']};
}}
.poll {{
  margin-top:28px; display:flex; gap:14px;
}}
.poll-btn {{
  flex:1; padding:18px; border-radius:8px; text-align:center;
  border:1px solid {t['border']}; background:{t['bg_alt']};
  font-size:20px; font-weight:600; letter-spacing:0.04em; color:{t['ink']};
}}
.poll-btn.primary {{
  border-color:{t['accent']}; background:{t['accent_soft']}; color:{t['accent']};
}}
</style></head><body><div class="page">
  <div class="top-row">
    <div class="eyebrow">{eyebrow}</div>
    <div class="stamp">{score}</div>
  </div>
  <h1 class="serif" style="font-size:66px;margin-top:18px;">{headline}</h1>
  <div class="hero-frame"><img src="{hero_uri}" alt=""></div>
  <div class="verdict-row">
    <div class="serif" style="font-size:40px;">{safe_rich_text(pin.get('verdict', 'It fits your closet.'))}</div>
    <div class="badge">{badge}</div>
  </div>
  <p class="quote">{quote}</p>
  <div class="poll">
    <div class="poll-btn primary">{poll_left}</div>
    <div class="poll-btn">{poll_right}</div>
  </div>
  {render_footer(footer_meta, pin.get("theme", "espresso"))}
</div></body></html>"""


# ─── Instagram Carousel Slides (1080 x 1350, 4:5) ───

def build_carousel_slide_html(
    slide: dict[str, Any],
    idx: int,
    total: int,
    default_theme: str,
    footer_meta: str,
    assets_dir: pathlib.Path,
) -> str:
    t = theme_tokens(slide.get("theme", default_theme))
    kind = slide.get("kind", "point")
    progress_txt = f"{idx:02d} / {total:02d}"
    eyebrow = safe_rich_text(slide.get("eyebrow", "RUELLA"))

    header = f"""
<div style="display:flex;align-items:center;justify-content:space-between;margin-bottom:26px;">
  <div class="eyebrow">{eyebrow}</div>
  <div style="font-size:15px;font-weight:600;letter-spacing:0.16em;color:{t['muted']};">{progress_txt}</div>
</div>
"""

    if kind == "cover":
        hero = resolve_asset(slide.get("image"), assets_dir)
        hero_uri = hero.resolve().as_uri() if hero else ""
        cue = html.escape(slide.get("cue", "Swipe →"))
        hero_bg = html.escape(slide.get("image_bg", t["well"]))
        hero_fit = html.escape(slide.get("image_fit", "contain"))
        hero_block = (
            f"""<div style="width:100%;height:600px;border-radius:10px;overflow:hidden;border:1px solid {t['border']};background:{hero_bg};margin-top:30px;display:flex;align-items:center;justify-content:center;">
                  <img src="{hero_uri}" style="width:100%;height:100%;object-fit:{hero_fit};" alt="">
                </div>"""
            if hero_uri
            else ""
        )
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1350)}
.page {{ width:1080px; height:1350px; padding:66px 68px 50px; display:flex; flex-direction:column; }}
.cue {{ margin-top:26px; font-size:20px; font-weight:600; letter-spacing:0.08em; color:{t['accent']}; }}
</style></head><body><div class="page">
  {header}
  <h1 class="serif" style="font-size:74px;">{safe_rich_text(slide.get('headline',''))}</h1>
  <p style="margin-top:22px;font-size:25px;line-height:1.48;color:{t['muted']};">{safe_rich_text(slide.get('body',''))}</p>
  {hero_block}
  <div class="cue">{cue}</div>
  {render_footer(footer_meta, slide.get("theme", default_theme))}
</div></body></html>"""

    if kind == "before_after":
        before = resolve_asset(slide.get("before_image"), assets_dir)
        after = resolve_asset(slide.get("after_image"), assets_dir)
        b_uri = before.resolve().as_uri() if before else ""
        a_uri = after.resolve().as_uri() if after else ""
        b_label = html.escape(slide.get("before_label", "BEFORE"))
        a_label = html.escape(slide.get("after_label", "AFTER"))
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1350)}
.page {{ width:1080px; height:1350px; padding:66px 68px 50px; display:flex; flex-direction:column; }}
.split {{ display:flex; gap:20px; margin-top:34px; flex:1; max-height:660px; }}
.pane {{
  flex:1; border-radius:10px; overflow:hidden; position:relative;
  border:1px solid {t['border']}; background:{t['well']};
}}
.pane img {{ width:100%; height:100%; object-fit:cover; }}
.pane.after img {{ object-fit:cover; padding:0; }}
.tag {{
  position:absolute; top:16px; left:16px; padding:7px 14px; border-radius:5px;
  font-size:13px; font-weight:700; letter-spacing:0.18em;
}}
.tag.before {{ background:rgba(26,25,24,0.72); color:#FAF8F4; }}
.tag.after {{ background:{t['accent']}; color:#FFFFFF; }}
</style></head><body><div class="page">
  {header}
  <h2 class="serif" style="font-size:62px;">{safe_rich_text(slide.get('headline',''))}</h2>
  <p style="margin-top:16px;font-size:23px;line-height:1.45;color:{t['muted']};">{safe_rich_text(slide.get('body',''))}</p>
  <div class="split">
    <div class="pane"><span class="tag before">{b_label}</span><img src="{b_uri}" alt=""></div>
    <div class="pane after"><span class="tag after">{a_label}</span><img src="{a_uri}" alt=""></div>
  </div>
  {f'<p style="margin-top:24px;font-size:21px;color:{t["ink"]};font-weight:500;">{safe_rich_text(slide.get("note",""))}</p>' if slide.get("note") else ''}
  {render_footer(footer_meta, slide.get("theme", default_theme))}
</div></body></html>"""

    if kind == "cta":
        badge = html.escape(slide.get("badge", "iOS & Android"))
        button = html.escape(slide.get("button", "Start Free · ruella.app"))
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1350)}
.page {{ width:1080px; height:1350px; padding:66px 68px 50px; display:flex; flex-direction:column; }}
.center {{ flex:1; display:flex; flex-direction:column; justify-content:center; align-items:flex-start; }}
.pill {{
  display:inline-block; padding:9px 18px; border-radius:6px;
  border:1px solid {t['accent']}; background:{t['accent_soft']};
  color:{t['accent']}; font-size:15px; font-weight:700; letter-spacing:0.16em;
  text-transform:uppercase; margin-bottom:28px;
}}
.cta-box {{
  margin-top:44px; padding:24px 34px; border-radius:8px;
  background:{t['accent']}; color:#FFFFFF;
  font-size:25px; font-weight:600; letter-spacing:0.01em;
}}
</style></head><body><div class="page">
  {header}
  <div class="center">
    <span class="pill">{badge}</span>
    <h2 class="serif" style="font-size:82px;line-height:1.04;">{safe_rich_text(slide.get('headline','Rediscover your <em>wardrobe.</em>'))}</h2>
    <p style="margin-top:26px;font-size:27px;line-height:1.5;color:{t['muted']};max-width:860px;">{safe_rich_text(slide.get('body',''))}</p>
    <div class="cta-box">{button}</div>
    {f'<p style="margin-top:24px;font-size:19px;color:{t["muted"]};">{safe_rich_text(slide.get("note",""))}</p>' if slide.get("note") else ''}
  </div>
  {render_footer(footer_meta, slide.get("theme", default_theme))}
</div></body></html>"""

    # Default: numbered editorial point slide
    num = html.escape(slide.get("number", f"{idx - 1:02d}"))
    stat = slide.get("stat")
    stat_html = (
        f"""<div style="margin-top:42px;padding:28px 32px;background:{t['bg_alt']};border:1px solid {t['border']};border-radius:10px;border-left:4px solid {t['accent']};">
              <div style="font-family:'Playfair Display',Georgia,serif;font-size:48px;font-weight:600;color:{t['ink']};">{safe_rich_text(stat.get('value',''))}</div>
              <div style="margin-top:6px;font-size:20px;color:{t['muted']};">{safe_rich_text(stat.get('label',''))}</div>
            </div>"""
        if isinstance(stat, dict)
        else ""
    )
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1350)}
.page {{ width:1080px; height:1350px; padding:66px 68px 50px; display:flex; flex-direction:column; }}
.center {{ flex:1; display:flex; flex-direction:column; justify-content:center; }}
.big-num {{
  font-family:'Playfair Display',Georgia,serif; font-size:128px;
  font-style:italic; font-weight:500; color:{t['accent']}; line-height:0.95;
  margin-bottom:26px; opacity:0.92;
}}
</style></head><body><div class="page">
  {header}
  <div class="center">
    <div class="big-num">{num}</div>
    <h2 class="serif" style="font-size:66px;line-height:1.08;">{safe_rich_text(slide.get('headline',''))}</h2>
    <div class="rule" style="width:96px;height:2px;background:{t['accent']};margin:30px 0;"></div>
    <p style="font-size:28px;line-height:1.52;color:{t['muted']};">{safe_rich_text(slide.get('body',''))}</p>
    {stat_html}
  </div>
  {render_footer(footer_meta, slide.get("theme", default_theme))}
</div></body></html>"""


# ─── Vertical 9:16 Reel / Short / TikTok Scenes (1080 x 1920) ───

def build_reel_scene_html(
    scene: dict[str, Any],
    assets_dir: pathlib.Path,
) -> str:
    t = theme_tokens(scene.get("theme", "light"))
    kind = scene.get("kind", "hook")
    eyebrow = safe_rich_text(scene.get("eyebrow", "RUELLA"))
    headline = safe_rich_text(scene.get("headline", ""))
    sub = safe_rich_text(scene.get("sub", ""))
    footer_meta = scene.get("footer", "ruella.app")

    if kind == "hook":
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1920)}
.page {{ width:1080px; height:1920px; padding:160px 80px 140px; display:flex; flex-direction:column; justify-content:center; }}
.accent-bar {{ width:88px; height:3px; background:{t['accent']}; margin-bottom:36px; }}
</style></head><body><div class="page">
  <div class="accent-bar"></div>
  <div class="eyebrow" style="font-size:19px;">{eyebrow}</div>
  <h1 class="serif" style="font-size:96px;margin-top:26px;line-height:1.05;">{headline}</h1>
  {f'<p style="margin-top:34px;font-size:32px;line-height:1.45;color:{t["muted"]};">{sub}</p>' if sub else ''}
  <div style="position:absolute;left:80px;right:80px;bottom:130px;">{render_footer(footer_meta, scene.get("theme", "light"))}</div>
</div></body></html>"""

    if kind == "photo_reveal":
        img = resolve_asset(scene.get("image"), assets_dir)
        img_uri = img.resolve().as_uri() if img else ""
        label = html.escape(scene.get("label", ""))
        label_accent = bool(scene.get("label_accent", False))
        badge_style = (
            f"background:{t['accent']};color:#FFFFFF;"
            if label_accent
            else "background:rgba(26,25,24,0.78);color:#FAF8F4;"
        )
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1920)}
.page {{ width:1080px; height:1920px; padding:130px 72px 120px; display:flex; flex-direction:column; }}
.frame {{
  width:100%; height:1120px; margin-top:42px; border-radius:16px; overflow:hidden;
  background:{t['well']}; border:1px solid {t['border']}; position:relative;
  display:flex; align-items:center; justify-content:center;
}}
.frame img {{ width:100%; height:100%; object-fit:cover; }}
.pill {{
  position:absolute; top:28px; left:28px; padding:12px 22px; border-radius:7px;
  font-size:18px; font-weight:700; letter-spacing:0.18em; {badge_style}
}}
</style></head><body><div class="page">
  <div class="eyebrow" style="font-size:18px;">{eyebrow}</div>
  <h2 class="serif" style="font-size:66px;margin-top:16px;">{headline}</h2>
  <div class="frame">
    {f'<span class="pill">{label}</span>' if label else ''}
    <img src="{img_uri}" alt="">
  </div>
  {f'<p style="margin-top:28px;font-size:28px;color:{t["muted"]};line-height:1.4;">{sub}</p>' if sub else ''}
  <div style="margin-top:auto;">{render_footer(footer_meta, scene.get("theme", "light"))}</div>
</div></body></html>"""

    if kind == "phone_showcase":
        screen = resolve_asset(scene.get("screen_image"), assets_dir)
        look = resolve_asset(scene.get("look_image"), assets_dir)
        s_uri = screen.resolve().as_uri() if screen else ""
        l_uri = look.resolve().as_uri() if look else ""
        return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1920)}
.page {{ width:1080px; height:1920px; padding:130px 68px 120px; display:flex; flex-direction:column; }}
.stage {{
  margin-top:46px; display:flex; gap:24px; align-items:center; justify-content:center;
  height:1100px;
}}
.phone {{
  width:510px; height:960px; border-radius:36px; overflow:hidden;
  border:8px solid #1E1A17; background:#1E1A17;
  box-shadow:0 30px 60px rgba(0,0,0,0.22); flex-shrink:0;
}}
.phone img {{ width:100%; height:100%; object-fit:cover; }}
.card {{
  flex:1; height:760px; border-radius:14px; overflow:hidden;
  border:1px solid {t['border']}; background:{t['well']};
}}
.card img {{ width:100%; height:100%; object-fit:cover; }}
</style></head><body><div class="page">
  <div class="eyebrow" style="font-size:18px;">{eyebrow}</div>
  <h2 class="serif" style="font-size:66px;margin-top:16px;">{headline}</h2>
  <div class="stage">
    {f'<div class="phone"><img src="{s_uri}" alt=""></div>' if s_uri else ''}
    {f'<div class="card"><img src="{l_uri}" alt=""></div>' if l_uri else ''}
  </div>
  {f'<p style="margin-top:20px;font-size:28px;color:{t["muted"]};line-height:1.4;">{sub}</p>' if sub else ''}
  <div style="margin-top:auto;">{render_footer(footer_meta, scene.get("theme", "light"))}</div>
</div></body></html>"""

    # cta
    button = html.escape(scene.get("button", "ruella.app"))
    cta_mark = monogram_uri(scene.get("theme", "espresso"))
    mark_html = (
        f'<img src="{cta_mark}" style="width:42px;height:42px;object-fit:contain;" alt="">'
        if cta_mark
        else '<span class="footer-dot" style="width:12px;height:12px;"></span>'
    )
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>
{base_css(t, 1080, 1920)}
.page {{ width:1080px; height:1920px; padding:160px 80px 140px; display:flex; flex-direction:column; justify-content:center; align-items:flex-start; }}
.wordmark {{ font-family:'Playfair Display',Georgia,serif; font-size:42px; letter-spacing:0.22em; color:{t['ink']}; margin-bottom:26px; display:flex; align-items:center; gap:14px; }}
.btn {{ margin-top:46px; padding:26px 44px; border-radius:10px; background:{t['accent']}; color:#FFFFFF; font-size:30px; font-weight:600; }}
</style></head><body><div class="page">
  <div class="wordmark">{mark_html}<span>RUELLA</span></div>
  <h1 class="serif" style="font-size:94px;line-height:1.04;">{headline}</h1>
  {f'<p style="margin-top:32px;font-size:32px;line-height:1.45;color:{t["muted"]};">{sub}</p>' if sub else ''}
  <div class="btn">{button}</div>
  <div style="position:absolute;left:80px;right:80px;bottom:130px;">{render_footer(footer_meta, scene.get("theme", "espresso"))}</div>
</div></body></html>"""


def assemble_reel_mp4(
    ffmpeg: str,
    scene_pngs: list[pathlib.Path],
    scenes: list[dict[str, Any]],
    out_mp4: pathlib.Path,
    thumb_jpg: pathlib.Path,
) -> float:
    """Build a 1080x1920 H.264/AAC MP4 with subtle Ken Burns zoom + xfade transitions."""
    if not scene_pngs:
        raise ValueError("No reel scenes provided.")

    fps = 30
    inputs: list[str] = []
    filters: list[str] = []
    durations: list[float] = []

    for i, (png, sc) in enumerate(zip(scene_pngs, scenes)):
        dur = max(1.2, float(sc.get("duration", 2.8)))
        durations.append(dur)
        frames = int(round(dur * fps))
        inputs.extend(["-i", str(png)])
        # Subtle editorial zoom (1.0 -> 1.035) to keep scenes alive without jitter.
        zoom_step = 0.035 / max(1, frames)
        filters.append(
            f"[{i}:v]scale=1134:2016,zoompan=z='min(1.0+on*{zoom_step:.6f},1.035)':"
            f"x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={frames}:s=1080x1920:fps={fps},"
            f"format=yuv420p,setsar=1[v{i}]"
        )

    if len(scene_pngs) == 1:
        v_out = "[v0]"
        total_dur = durations[0]
    else:
        prev_label = "[v0]"
        elapsed = durations[0]
        for i in range(1, len(scene_pngs)):
            trans = str(scenes[i].get("transition", "fade"))
            trans_dur = min(
                float(scenes[i].get("transition_duration", 0.45)),
                durations[i - 1] * 0.4,
                durations[i] * 0.4,
            )
            offset = max(0.1, elapsed - trans_dur)
            out_label = f"[x{i}]"
            filters.append(
                f"{prev_label}[v{i}]xfade=transition={trans}:duration={trans_dur:.3f}:offset={offset:.3f}{out_label}"
            )
            prev_label = out_label
            elapsed = offset + durations[i]
        v_out = prev_label
        total_dur = elapsed

    # Quiet stereo AAC stream so Instagram/YouTube/TikTok accept the container universally.
    inputs.extend(["-f", "lavfi", "-t", f"{total_dur:.3f}", "-i", "anullsrc=r=44100:cl=stereo"])
    audio_idx = len(scene_pngs)

    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        ffmpeg,
        "-y",
        *inputs,
        "-filter_complex",
        ";".join(filters),
        "-map",
        v_out,
        "-map",
        f"{audio_idx}:a",
        "-c:v",
        "libx264",
        "-preset",
        "medium",
        "-crf",
        "20",
        "-pix_fmt",
        "yuv420p",
        "-r",
        str(fps),
        "-c:a",
        "aac",
        "-b:a",
        "128k",
        "-shortest",
        "-movflags",
        "+faststart",
        str(out_mp4),
    ]
    run = subprocess.run(cmd, capture_output=True, text=True)
    if run.returncode != 0:
        raise RuntimeError(f"ffmpeg failed ({run.returncode}):\n{run.stderr[-1800:]}")

    thumb_ts = min(total_dur * 0.45, max(0.2, total_dur - 0.3))
    thumb_cmd = [
        ffmpeg,
        "-y",
        "-ss",
        f"{thumb_ts:.2f}",
        "-i",
        str(out_mp4),
        "-frames:v",
        "1",
        "-q:v",
        "2",
        str(thumb_jpg),
    ]
    t_run = subprocess.run(thumb_cmd, capture_output=True, text=True)
    if t_run.returncode != 0:
        raise RuntimeError(f"ffmpeg thumbnail failed:\n{t_run.stderr[-800:]}")
    return round(total_dur, 2)


def build_preview_html(rendered: dict[str, Any], out_dir: pathlib.Path) -> str:
    def rel(path_str: str) -> str:
        return html.escape(os.path.relpath(path_str, out_dir))

    pins_html = "".join(
        f"""<div class="card">
              <img src="{rel(p['file'])}" alt="{html.escape(p['id'])}">
              <div class="meta"><b>{html.escape(p['id'])}</b> · {html.escape(p.get('lang','').upper())}</div>
              <div class="cap">{html.escape(p.get('title',''))}</div>
            </div>"""
        for p in rendered.get("pins", [])
    )
    carousels_html = "".join(
        f"""<div class="group">
              <h3>{html.escape(c['id'])} <span class="badge">IG Carousel · {len(c['files'])} slides</span></h3>
              <div class="strip">{''.join(f'<img src="{rel(f)}" alt="">' for f in c['files'])}</div>
              <p class="cap">{html.escape(c.get('caption',''))}</p>
            </div>"""
        for c in rendered.get("carousels", [])
    )
    reels_html = "".join(
        f"""<div class="group">
              <h3>{html.escape(r['id'])} <span class="badge">9:16 Video · {r.get('duration_sec',0)}s</span></h3>
              <div class="video-row">
                <video controls poster="{rel(r['thumb'])}" src="{rel(r['file'])}"></video>
                <div class="cap-box">
                  <b>{html.escape(r.get('title',''))}</b>
                  <p>{html.escape(r.get('caption',''))}</p>
                  <p class="tags">{html.escape(' '.join('#'+t for t in r.get('tags',[])))}</p>
                </div>
              </div>
            </div>"""
        for r in rendered.get("reels", [])
    )

    return f"""<!doctype html><html><head><meta charset="utf-8"><title>Ruella Marketing Preview</title>
<style>
body {{ font-family: system-ui, sans-serif; background:#FAF8F4; color:#1A1918; margin:0; padding:36px; }}
h1 {{ font-family: Georgia, serif; font-size:34px; margin:0 0 8px; }}
h2 {{ font-family: Georgia, serif; margin:34px 0 14px; border-bottom:1px solid #E2DDD3; padding-bottom:8px; }}
.sub {{ color:#6C665E; margin-bottom:28px; }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(260px, 1fr)); gap:20px; }}
.card {{ background:#fff; border:1px solid #E2DDD3; border-radius:10px; padding:12px; }}
.card img {{ width:100%; border-radius:6px; display:block; }}
.meta {{ margin-top:10px; font-size:12px; color:#B5654D; letter-spacing:0.08em; }}
.cap {{ margin-top:6px; font-size:13px; color:#4C4742; white-space:pre-line; }}
.group {{ background:#fff; border:1px solid #E2DDD3; border-radius:10px; padding:18px; margin-bottom:20px; }}
.badge {{ font-size:12px; color:#B5654D; font-weight:600; margin-left:8px; }}
.strip {{ display:flex; gap:12px; overflow-x:auto; padding-bottom:8px; }}
.strip img {{ height:300px; border-radius:6px; border:1px solid #E2DDD3; }}
.video-row {{ display:flex; gap:20px; align-items:flex-start; flex-wrap:wrap; }}
video {{ width:270px; border-radius:10px; border:1px solid #E2DDD3; background:#000; }}
.cap-box {{ max-width:520px; font-size:14px; line-height:1.5; }}
.tags {{ color:#B5654D; font-size:13px; }}
</style></head><body>
  <h1>Ruella — Sample Week Content Preview</h1>
  <div class="sub">Week: {html.escape(rendered.get('week', ''))} · Rendered locally ($0 Vertex AI)</div>
  {f'<h2>Pinterest Pins ({len(rendered.get("pins", []))})</h2><div class="grid">{pins_html}</div>' if pins_html else ''}
  {f'<h2>Instagram Carousels ({len(rendered.get("carousels", []))})</h2>{carousels_html}' if carousels_html else ''}
  {f'<h2>Reels / Shorts / TikTok ({len(rendered.get("reels", []))})</h2>{reels_html}' if reels_html else ''}
</body></html>"""


def render_plan(
    plan_path: pathlib.Path,
    assets_dir: pathlib.Path,
    out_dir: pathlib.Path,
    only: str = "all",
) -> dict[str, Any]:
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    chrome = find_chrome()
    ffmpeg = find_ffmpeg() if only in ("all", "reels") else ""
    out_dir.mkdir(parents=True, exist_ok=True)

    rendered: dict[str, Any] = {
        "week": plan.get("week", plan_path.stem),
        "generated_by": "gemini-subscription+local-renderer",
        "pins": [],
        "carousels": [],
        "reels": [],
    }

    with tempfile.TemporaryDirectory() as work_str:
        work = pathlib.Path(work_str)

        if only in ("all", "pins"):
            for pin in plan.get("pins", []):
                pid = pin["id"]
                out_file = out_dir / "pins" / f"{pid}.jpg"
                render_html_file(
                    chrome, build_pin_html(pin, assets_dir), 1000, 1500, out_file, work, "JPEG"
                )
                print(f"OK  pin      {out_file}  1000x1500")
                rendered["pins"].append(
                    {
                        "id": pid,
                        "lang": pin.get("lang", "en"),
                        "title": pin.get("pin_title", ""),
                        "description": pin.get("pin_description", ""),
                        "alt_text": pin.get("alt_text", pin.get("pin_title", "")),
                        "link": pin.get("link", "https://ruella.app"),
                        "board_key": pin.get("board_key", "smart_closet"),
                        "schedule": pin.get("schedule", ""),
                        "file": str(out_file.resolve()),
                    }
                )

        if only in ("all", "carousels"):
            for car in plan.get("carousels", []):
                cid = car["id"]
                slides = car.get("slides", [])
                files: list[str] = []
                default_theme = car.get("theme", "light")
                footer_meta = car.get("footer", "ruella.app")
                for i, sl in enumerate(slides, start=1):
                    out_file = out_dir / "carousels" / cid / f"slide-{i:02d}.jpg"
                    slide_html = build_carousel_slide_html(
                        sl, i, len(slides), default_theme, footer_meta, assets_dir
                    )
                    render_html_file(chrome, slide_html, 1080, 1350, out_file, work, "JPEG")
                    print(f"OK  carousel {out_file}  1080x1350")
                    files.append(str(out_file.resolve()))
                rendered["carousels"].append(
                    {
                        "id": cid,
                        "lang": car.get("lang", "en"),
                        "caption": car.get("caption", ""),
                        "tags": car.get("tags", []),
                        "schedule": car.get("schedule", ""),
                        "files": files,
                    }
                )

        if only in ("all", "reels"):
            for reel in plan.get("reels", []):
                rid = reel["id"]
                scenes = reel.get("scenes", [])
                scene_pngs: list[pathlib.Path] = []
                for i, sc in enumerate(scenes, start=1):
                    png = work / f"{rid}-scene-{i:02d}.png"
                    render_html_file(
                        chrome, build_reel_scene_html(sc, assets_dir), 1080, 1920, png, work, "PNG"
                    )
                    scene_pngs.append(png)
                out_mp4 = out_dir / "reels" / rid / f"{rid}.mp4"
                thumb_jpg = out_dir / "reels" / rid / "thumb.jpg"
                dur = assemble_reel_mp4(ffmpeg, scene_pngs, scenes, out_mp4, thumb_jpg)
                print(f"OK  reel     {out_mp4}  1080x1920 ({dur}s)")
                rendered["reels"].append(
                    {
                        "id": rid,
                        "lang": reel.get("lang", "en"),
                        "title": reel.get("title", ""),
                        "caption": reel.get("caption", ""),
                        "tags": reel.get("tags", []),
                        "platforms": reel.get("platforms", ["instagram", "youtube", "tiktok"]),
                        "schedule": reel.get("schedule", ""),
                        "duration_sec": dur,
                        "file": str(out_mp4.resolve()),
                        "thumb": str(thumb_jpg.resolve()),
                    }
                )

    manifest_path = out_dir / "manifest_rendered.json"
    manifest_path.write_text(json.dumps(rendered, ensure_ascii=False, indent=2), encoding="utf-8")
    preview_path = out_dir / "preview.html"
    preview_path.write_text(build_preview_html(rendered, out_dir), encoding="utf-8")
    print(f"OK  manifest {manifest_path}")
    print(f"OK  preview  {preview_path}")
    return rendered


def main() -> None:
    parser = argparse.ArgumentParser(description="Render Ruella marketing assets locally.")
    parser.add_argument("--plan", required=True, type=pathlib.Path)
    parser.add_argument("--assets", required=True, type=pathlib.Path)
    parser.add_argument("--out", required=True, type=pathlib.Path)
    parser.add_argument("--only", choices=("all", "pins", "carousels", "reels"), default="all")
    args = parser.parse_args()
    render_plan(args.plan, args.assets, args.out, only=args.only)


if __name__ == "__main__":
    main()
