#!/usr/bin/env python3
"""Read-only local Content Factory Dashboard for Ruella.

Serves a local editorial web dashboard showing scheduled queues, live published
post performance (Pinterest via Zernio, Instagram via Meta Graph v22.0, YouTube
Data API v3 once OAuth is completed, TikTok deferred), and local rendered weeks.

Pure Python stdlib (zero pip deps, zero Vertex AI, strictly read-only GET routes,
zero secret material ever serialized or logged).

Usage:
    python3 tools/marketing/dashboard.py [--host 0.0.0.0] [--port 8787]
"""
from __future__ import annotations

import argparse
import datetime
import http.server
import json
import mimetypes
import pathlib
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

HERE = pathlib.Path(__file__).resolve().parent
REPO_ROOT = HERE.parent.parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import publish  # noqa: E402

DEFAULT_CHANNELS = HERE / "channels.json"
DEFAULT_CREDS_DIR = pathlib.Path.home() / ".config" / "ruella" / "social"
DEFAULT_WEEKS_DIR = REPO_ROOT / "build" / "marketing" / "weeks"
BRANDING_DIR = REPO_ROOT / "assets" / "branding"
FONTS_DIR = REPO_ROOT / "tools" / "fonts"


def _safe_resolve_under(base_dir: pathlib.Path, rel_path: str) -> pathlib.Path | None:
    """Resolve rel_path strictly inside base_dir, rejecting path traversal."""
    cleaned = urllib.parse.unquote(rel_path).lstrip("/")
    if not cleaned or "\x00" in cleaned:
        return None
    try:
        base_resolved = base_dir.resolve()
        candidate = (base_resolved / cleaned).resolve()
        candidate.relative_to(base_resolved)
    except (ValueError, OSError):
        return None
    if not candidate.is_file():
        return None
    return candidate


def _board_name_map(channels: dict[str, Any]) -> dict[str, str]:
    out: dict[str, str] = {}
    for key, val in (channels.get("pinterest", {}).get("boards") or {}).items():
        if isinstance(val, dict) and val.get("id"):
            out[str(val["id"])] = str(val.get("name", key))
    return out


def _as_int(value: Any) -> int:
    try:
        if value is None or isinstance(value, bool):
            return 0
        return int(float(value))
    except (TypeError, ValueError):
        return 0


def _fetch_zernio_feed(
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
) -> dict[str, Any]:
    z_cfg = channels.get("zernio", {})
    p_cfg = channels.get("pinterest", {})
    board_names = _board_name_map(channels)
    api_base = str(z_cfg.get("api_base", "https://zernio.com/api/v1")).rstrip("/")
    cred_path = creds_dir / z_cfg.get("credentials_file", "zernio.json")
    if not cred_path.exists():
        return {"status": "missing_creds", "scheduled": [], "published": [], "failed": [], "error": "zernio.json not found"}
    try:
        api_key = publish.load_json_secret(cred_path)["api_key"]
        hdrs = {"Authorization": f"Bearer {api_key}"}
        posts_res = publish._http_json("GET", f"{api_base}/posts?limit=50", headers=hdrs, timeout=20)
        analytics_res: dict[str, Any] = {}
        try:
            analytics_res = publish._http_json("GET", f"{api_base}/analytics?limit=50", headers=hdrs, timeout=20)
        except Exception:
            analytics_res = {}

        analytics_by_id: dict[str, dict[str, Any]] = {}
        for row in (analytics_res.get("posts") or []):
            if not isinstance(row, dict):
                continue
            for id_key in ("postId", "_id", "id", "externalPostId", "platformPostId"):
                rid = row.get(id_key)
                if rid:
                    analytics_by_id[str(rid)] = row

        scheduled: list[dict[str, Any]] = []
        published: list[dict[str, Any]] = []
        failed: list[dict[str, Any]] = []

        for post in (posts_res.get("posts") or []):
            if not isinstance(post, dict):
                continue
            pid = str(post.get("_id") or post.get("id") or "")
            status = str(post.get("status") or "").lower()
            plat_entries = post.get("platforms") or []
            p_entry = plat_entries[0] if plat_entries and isinstance(plat_entries[0], dict) else {}
            platform = str(p_entry.get("platform") or "pinterest").lower()
            pdata = p_entry.get("platformSpecificData") if isinstance(p_entry.get("platformSpecificData"), dict) else {}
            board_id = str(pdata.get("boardId") or "")
            board_name = board_names.get(board_id, board_id or "Default")
            media_items = post.get("mediaItems") or []
            thumb = ""
            if media_items and isinstance(media_items[0], dict):
                thumb = str(media_items[0].get("url") or "")

            a_row = analytics_by_id.get(pid) or analytics_by_id.get(str(p_entry.get("platformPostId") or "")) or {}
            a_metrics = a_row.get("metrics") if isinstance(a_row.get("metrics"), dict) else a_row
            views = _as_int(a_metrics.get("impressions") or a_metrics.get("views"))
            saves = _as_int(a_metrics.get("saves") or a_metrics.get("saved"))
            clicks = _as_int(a_metrics.get("clicks"))
            likes = _as_int(a_metrics.get("likes"))
            comments = _as_int(a_metrics.get("comments"))
            shares = _as_int(a_metrics.get("shares"))

            entry = {
                "id": pid,
                "platform": platform,
                "status": status or "unknown",
                "title": str(pdata.get("title") or post.get("title") or post.get("content") or "")[:120],
                "caption": str(post.get("content") or "")[:280],
                "board": board_name if platform == "pinterest" else "",
                "link": str(pdata.get("link") or ""),
                "post_url": str(p_entry.get("platformPostUrl") or post.get("platformPostUrl") or a_row.get("platformPostUrl") or ""),
                "thumb_url": thumb,
                "scheduled_for": str(post.get("scheduledFor") or ""),
                "published_at": str(post.get("publishedAt") or p_entry.get("publishedAt") or ""),
                "metrics": {
                    "views": views,
                    "likes": likes,
                    "comments": comments,
                    "saves": saves,
                    "clicks": clicks,
                    "shares": shares,
                },
            }
            if status in ("scheduled", "queued", "pending"):
                scheduled.append(entry)
            elif status in ("failed", "error"):
                failed.append(entry)
            else:
                published.append(entry)

        scheduled.sort(key=lambda x: x["scheduled_for"] or "9999")
        published.sort(key=lambda x: x["published_at"] or "", reverse=True)
        return {
            "status": "ok",
            "username": p_cfg.get("username", "@ruellaapp"),
            "boards_count": len(p_cfg.get("boards", {})),
            "scheduled": scheduled,
            "published": published,
            "failed": failed,
            "error": "",
        }
    except Exception as e:
        return {
            "status": "error",
            "username": p_cfg.get("username", "@ruellaapp"),
            "boards_count": len(p_cfg.get("boards", {})),
            "scheduled": [],
            "published": [],
            "failed": [],
            "error": publish._redact(str(e))[:220],
        }


def _fetch_instagram_feed(
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
) -> dict[str, Any]:
    ig_cfg = channels.get("instagram", {})
    api_base = str(ig_cfg.get("api_base", "https://graph.facebook.com/v22.0")).rstrip("/")
    ig_id = str(ig_cfg.get("ig_user_id", ""))
    cred_path = creds_dir / ig_cfg.get("credentials_file", "instagram.json")
    if not cred_path.exists():
        return {"status": "missing_creds", "profile": {}, "posts": [], "insights_available": False, "insights_note": "instagram.json not found", "error": ""}
    try:
        token = publish.load_json_secret(cred_path)["access_token"]
        q_tok = urllib.parse.quote(token)
        prof = publish._http_json(
            "GET",
            f"{api_base}/{ig_id}?fields=id,username,name,followers_count,media_count&access_token={q_tok}",
            timeout=20,
        )
        media_res = publish._http_json(
            "GET",
            f"{api_base}/{ig_id}/media?fields=id,caption,media_type,media_product_type,permalink,timestamp,like_count,comments_count,thumbnail_url,media_url&limit=30&access_token={q_tok}",
            timeout=20,
        )
        insights_available = True
        insights_note = ""
        posts: list[dict[str, Any]] = []
        for m in (media_res.get("data") or []):
            if not isinstance(m, dict):
                continue
            mid = str(m.get("id") or "")
            views = 0
            reach = 0
            saves = 0
            shares = 0
            if insights_available and mid:
                try:
                    ins = publish._http_json(
                        "GET",
                        f"{api_base}/{mid}/insights?metric=views,reach,saved,shares&access_token={q_tok}",
                        timeout=15,
                    )
                    for row in (ins.get("data") or []):
                        name = row.get("name")
                        vals = row.get("values") or []
                        val = _as_int(vals[0].get("value")) if vals and isinstance(vals[0], dict) else 0
                        if name == "views":
                            views = val
                        elif name == "reach":
                            reach = val
                        elif name == "saved":
                            saves = val
                        elif name == "shares":
                            shares = val
                except Exception as ie:
                    msg = publish._redact(str(ie))
                    if "permission" in msg.lower() or "100" in msg or "200" in msg or "insights" in msg.lower():
                        insights_available = False
                        insights_note = "Grant instagram_manage_insights scope for views, reach, saves & shares."
            caption = str(m.get("caption") or "")
            first_line = caption.splitlines()[0] if caption else m.get("media_type", "Post")
            mtype = str(m.get("media_product_type") or m.get("media_type") or "POST")
            posts.append(
                {
                    "id": mid,
                    "platform": "instagram",
                    "status": "published",
                    "media_type": mtype,
                    "title": first_line[:110],
                    "caption": caption[:280],
                    "post_url": str(m.get("permalink") or ""),
                    "thumb_url": str(m.get("thumbnail_url") or m.get("media_url") or ""),
                    "published_at": str(m.get("timestamp") or ""),
                    "metrics": {
                        "views": views,
                        "reach": reach,
                        "likes": _as_int(m.get("like_count")),
                        "comments": _as_int(m.get("comments_count")),
                        "saves": saves,
                        "shares": shares,
                        "clicks": 0,
                    },
                }
            )
        posts.sort(key=lambda x: x["published_at"] or "", reverse=True)
        return {
            "status": "ok",
            "profile": {
                "id": str(prof.get("id") or ig_id),
                "username": f"@{prof.get('username', 'ruellaapp')}",
                "followers_count": _as_int(prof.get("followers_count")),
                "media_count": _as_int(prof.get("media_count")),
            },
            "posts": posts,
            "insights_available": insights_available,
            "insights_note": insights_note,
            "error": "",
        }
    except Exception as e:
        return {
            "status": "error",
            "profile": {"username": ig_cfg.get("username", "@ruellaapp")},
            "posts": [],
            "insights_available": False,
            "insights_note": "",
            "error": publish._redact(str(e))[:220],
        }


def _fetch_youtube_feed(
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
) -> dict[str, Any]:
    yt_cfg = channels.get("youtube", {})
    cs_path = creds_dir / yt_cfg.get("client_secret_file", "youtube_client_secret.json")
    tk_path = creds_dir / yt_cfg.get("token_file", "youtube_token.json")
    if not cs_path.exists():
        return {"status": "missing_creds", "channel": {}, "videos": [], "scheduled": [], "action": "Add youtube_client_secret.json", "error": ""}
    if not tk_path.exists():
        return {"status": "needs_oauth", "channel": {"handle": yt_cfg.get("handle", "@ruellaapp")}, "videos": [], "scheduled": [], "action": "python3 tools/marketing/youtube_auth.py", "error": ""}
    try:
        access_token = publish._refresh_youtube_access_token(yt_cfg, creds_dir)
        hdrs = {"Authorization": f"Bearer {access_token}"}
        ch_res = publish._http_json(
            "GET",
            "https://www.googleapis.com/youtube/v3/channels?part=snippet,statistics,contentDetails&mine=true",
            headers=hdrs,
            timeout=20,
        )
        items = ch_res.get("items") or []
        if not items:
            return {"status": "ok", "channel": {}, "videos": [], "scheduled": [], "action": "", "error": ""}
        ch = items[0]
        uploads_id = ch.get("contentDetails", {}).get("relatedPlaylists", {}).get("uploads", "")
        videos: list[dict[str, Any]] = []
        scheduled: list[dict[str, Any]] = []
        if uploads_id:
            pl_res = publish._http_json(
                "GET",
                f"https://www.googleapis.com/youtube/v3/playlistItems?part=contentDetails&playlistId={urllib.parse.quote(uploads_id)}&maxResults=15",
                headers=hdrs,
                timeout=20,
            )
            vids = [
                str(i.get("contentDetails", {}).get("videoId"))
                for i in (pl_res.get("items") or [])
                if i.get("contentDetails", {}).get("videoId")
            ]
            if vids:
                v_res = publish._http_json(
                    "GET",
                    f"https://www.googleapis.com/youtube/v3/videos?part=snippet,statistics,status&id={urllib.parse.quote(','.join(vids))}",
                    headers=hdrs,
                    timeout=20,
                )
                for v in (v_res.get("items") or []):
                    vid = str(v.get("id") or "")
                    sn = v.get("snippet") or {}
                    st = v.get("statistics") or {}
                    stt = v.get("status") or {}
                    thumbs = sn.get("thumbnails") or {}
                    t_url = (thumbs.get("medium") or thumbs.get("default") or {}).get("url", "")
                    publish_at = str(stt.get("publishAt") or "")
                    is_scheduled = (
                        stt.get("privacyStatus") == "private"
                        and bool(publish_at)
                        and publish._is_future_iso(publish_at)
                    )
                    entry = {
                        "id": vid,
                        "platform": "youtube",
                        "status": "scheduled" if is_scheduled else ("published" if stt.get("privacyStatus") == "public" else str(stt.get("privacyStatus") or "unlisted")),
                        "media_type": "SHORT",
                        "title": str(sn.get("title") or "")[:120],
                        "caption": str(sn.get("description") or "")[:280],
                        "post_url": f"https://www.youtube.com/shorts/{vid}" if vid else "",
                        "thumb_url": str(t_url),
                        "scheduled_for": publish_at if is_scheduled else "",
                        "published_at": "" if is_scheduled else str(sn.get("publishedAt") or ""),
                        "metrics": {
                            "views": _as_int(st.get("viewCount")),
                            "likes": _as_int(st.get("likeCount")),
                            "comments": _as_int(st.get("commentCount")),
                            "saves": 0,
                            "shares": 0,
                            "clicks": 0,
                        },
                    }
                    if is_scheduled:
                        scheduled.append(entry)
                    else:
                        videos.append(entry)
        stats = ch.get("statistics") or {}
        return {
            "status": "ok",
            "channel": {
                "id": str(ch.get("id") or ""),
                "title": str(ch.get("snippet", {}).get("title") or "Ruella"),
                "subscribers": _as_int(stats.get("subscriberCount")),
                "video_count": _as_int(stats.get("videoCount")),
                "view_count": _as_int(stats.get("viewCount")),
            },
            "videos": videos,
            "scheduled": scheduled,
            "action": "",
            "error": "",
        }
    except Exception as e:
        return {"status": "error", "channel": {}, "videos": [], "scheduled": [], "action": "", "error": publish._redact(str(e))[:220]}


def _scan_local_weeks(weeks_dir: pathlib.Path, channels: dict[str, Any]) -> list[dict[str, Any]]:
    if not weeks_dir.exists():
        return []
    weeks_resolved = weeks_dir.resolve()
    tiktok_enabled = bool(channels.get("tiktok", {}).get("enabled") and channels.get("tiktok", {}).get("account_id"))
    board_names = channels.get("pinterest", {}).get("boards", {})

    def to_media_url(abs_path_str: str) -> str:
        try:
            rel = pathlib.Path(abs_path_str).resolve().relative_to(weeks_resolved)
            return "/media/" + urllib.parse.quote(rel.as_posix())
        except (ValueError, OSError):
            return ""

    def entry_state(pub_log: dict[str, Any], plat: str, cid: str) -> dict[str, Any]:
        if plat == "tiktok" and not tiktok_enabled:
            return {"platform": plat, "state": "deferred", "url": ""}
        rec = pub_log.get(f"{plat}:{cid}")
        if not rec:
            return {"platform": plat, "state": "pending", "url": ""}
        summary = rec.get("summary") if isinstance(rec.get("summary"), dict) else {}
        st = str(summary.get("status") or "published").lower()
        url = str(summary.get("permalink") or summary.get("platformPostUrl") or summary.get("url") or "")
        return {"platform": plat, "state": st, "url": url, "published_at": str(rec.get("published_at") or "")}

    batches: list[dict[str, Any]] = []
    for manifest_path in sorted(weeks_dir.glob("*/out/manifest_rendered.json"), reverse=True):
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        except Exception:
            continue
        log_path = manifest_path.parent / "published_log.json"
        pub_log = publish.load_published_log(log_path)
        items: list[dict[str, Any]] = []

        for pin in manifest.get("pins", []):
            bkey = str(pin.get("board_key") or "smart_closet")
            binfo = board_names.get(bkey)
            bname = binfo.get("name", bkey) if isinstance(binfo, dict) else bkey
            items.append(
                {
                    "id": pin["id"],
                    "kind": "pin",
                    "title": pin.get("title", ""),
                    "description": pin.get("description", ""),
                    "board": bname,
                    "schedule": pin.get("schedule", ""),
                    "media_urls": [to_media_url(pin["file"])],
                    "states": [entry_state(pub_log, "pinterest", pin["id"])],
                }
            )
        for car in manifest.get("carousels", []):
            items.append(
                {
                    "id": car["id"],
                    "kind": "carousel",
                    "title": (car.get("caption") or car["id"]).splitlines()[0][:100],
                    "description": car.get("caption", ""),
                    "board": "",
                    "schedule": car.get("schedule", ""),
                    "media_urls": [to_media_url(f) for f in car.get("files", [])],
                    "states": [entry_state(pub_log, "instagram", car["id"])],
                }
            )
        for reel in manifest.get("reels", []):
            plats = [str(p).lower() for p in reel.get("platforms", [])]
            items.append(
                {
                    "id": reel["id"],
                    "kind": "reel",
                    "title": reel.get("title", reel["id"]),
                    "description": reel.get("caption", ""),
                    "board": "",
                    "duration_sec": reel.get("duration_sec", 0),
                    "schedule": reel.get("schedule", ""),
                    "media_urls": [to_media_url(reel["file"])],
                    "thumb_url": to_media_url(reel.get("thumb", "")),
                    "states": [entry_state(pub_log, p, reel["id"]) for p in plats],
                }
            )
        batches.append(
            {
                "week": str(manifest.get("week") or manifest_path.parent.parent.name),
                "folder": manifest_path.parent.parent.name,
                "approved": (manifest_path.parent / ".approved").exists(),
                "items": items,
            }
        )
    return batches


def _collect_local_queued_items(
    weeks_dir: pathlib.Path,
    channels: dict[str, Any],
) -> list[dict[str, Any]]:
    if not weeks_dir.exists():
        return []
    weeks_resolved = weeks_dir.resolve()
    board_names = channels.get("pinterest", {}).get("boards", {})

    def to_media_url(abs_path_str: str) -> str:
        if not abs_path_str:
            return ""
        try:
            rel = pathlib.Path(abs_path_str).resolve().relative_to(weeks_resolved)
            return "/media/" + urllib.parse.quote(rel.as_posix())
        except (ValueError, OSError):
            return ""

    def plat_enabled(plat: str) -> bool:
        cfg = channels.get(plat, {})
        if plat == "tiktok":
            return bool(cfg.get("enabled") and cfg.get("account_id"))
        return bool(cfg.get("enabled", True))

    queued: list[dict[str, Any]] = []
    zero_metrics = {"views": 0, "likes": 0, "comments": 0, "saves": 0, "clicks": 0, "shares": 0}
    for manifest_path in sorted(weeks_dir.glob("*/out/manifest_rendered.json")):
        if not (manifest_path.parent / ".approved").exists():
            continue
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        except Exception:
            continue
        pub_log = publish.load_published_log(manifest_path.parent / "published_log.json")

        for pin in manifest.get("pins", []):
            pid = str(pin.get("id") or "")
            sched = str(pin.get("schedule") or "")
            if not pid or not plat_enabled("pinterest") or f"pinterest:{pid}" in pub_log:
                continue
            if not publish._is_future_iso(sched):
                continue
            bkey = str(pin.get("board_key") or "smart_closet")
            binfo = board_names.get(bkey)
            bname = binfo.get("name", bkey) if isinstance(binfo, dict) else bkey
            queued.append(
                {
                    "id": pid,
                    "platform": "pinterest",
                    "status": "queued_local",
                    "media_type": "PIN",
                    "title": str(pin.get("title") or pid)[:120],
                    "caption": str(pin.get("description") or "")[:280],
                    "board": bname,
                    "post_url": "",
                    "thumb_url": to_media_url(str(pin.get("file") or "")),
                    "scheduled_for": sched,
                    "published_at": "",
                    "metrics": dict(zero_metrics),
                }
            )

        for car in manifest.get("carousels", []):
            cid = str(car.get("id") or "")
            sched = str(car.get("schedule") or "")
            if not cid or not plat_enabled("instagram") or f"instagram:{cid}" in pub_log:
                continue
            if not publish._is_future_iso(sched):
                continue
            files = car.get("files") or []
            caption = str(car.get("caption") or "")
            queued.append(
                {
                    "id": cid,
                    "platform": "instagram",
                    "status": "queued_local",
                    "media_type": "CAROUSEL",
                    "title": (caption.splitlines()[0] if caption else cid)[:120],
                    "caption": caption[:280],
                    "board": "",
                    "post_url": "",
                    "thumb_url": to_media_url(str(files[0]) if files else ""),
                    "scheduled_for": sched,
                    "published_at": "",
                    "metrics": dict(zero_metrics),
                }
            )

        for reel in manifest.get("reels", []):
            rid = str(reel.get("id") or "")
            sched = str(reel.get("schedule") or "")
            if not rid or not publish._is_future_iso(sched):
                continue
            for plat_raw in reel.get("platforms", []):
                plat = str(plat_raw).lower()
                if not plat_enabled(plat) or f"{plat}:{rid}" in pub_log:
                    continue
                queued.append(
                    {
                        "id": rid,
                        "platform": plat,
                        "status": "queued_local",
                        "media_type": "SHORT" if plat == "youtube" else ("REELS" if plat == "instagram" else "VIDEO"),
                        "title": str(reel.get("title") or rid)[:120],
                        "caption": str(reel.get("caption") or "")[:280],
                        "board": "",
                        "post_url": "",
                        "thumb_url": to_media_url(str(reel.get("thumb") or "")),
                        "scheduled_for": sched,
                        "published_at": "",
                        "metrics": dict(zero_metrics),
                    }
                )
    return queued


def collect_dashboard_data(
    *,
    channels_path: pathlib.Path = DEFAULT_CHANNELS,
    creds_dir: pathlib.Path = DEFAULT_CREDS_DIR,
    weeks_dir: pathlib.Path = DEFAULT_WEEKS_DIR,
    zernio_data: dict[str, Any] | None = None,
    ig_data: dict[str, Any] | None = None,
    yt_data: dict[str, Any] | None = None,
) -> dict[str, Any]:
    channels = publish.load_channels(channels_path)
    z = zernio_data if zernio_data is not None else _fetch_zernio_feed(channels, creds_dir)
    ig = ig_data if ig_data is not None else _fetch_instagram_feed(channels, creds_dir)
    yt = yt_data if yt_data is not None else _fetch_youtube_feed(channels, creds_dir)
    weeks = _scan_local_weeks(weeks_dir, channels)

    tiktok_cfg = channels.get("tiktok", {})
    tiktok_state = "enabled" if (tiktok_cfg.get("enabled") and tiktok_cfg.get("account_id")) else "deferred"

    local_queued = _collect_local_queued_items(weeks_dir, channels)
    seen_sched: set[tuple[str, str]] = set()
    scheduled_all: list[dict[str, Any]] = []
    for item in list(z.get("scheduled", [])) + list(yt.get("scheduled", [])) + local_queued:
        dedupe_key = (str(item.get("platform") or ""), str(item.get("id") or ""))
        if dedupe_key in seen_sched:
            continue
        seen_sched.add(dedupe_key)
        scheduled_all.append(item)
    scheduled_all.sort(key=lambda x: x.get("scheduled_for") or "9999")
    published_all = list(z.get("published", [])) + list(ig.get("posts", [])) + list(yt.get("videos", []))
    published_all.sort(key=lambda x: x.get("published_at") or "", reverse=True)

    pending_local = 0
    for w in weeks:
        for it in w.get("items", []):
            for st in it.get("states", []):
                if st.get("state") == "pending":
                    pending_local += 1

    total_views = 0
    total_engagement = 0
    for p in published_all:
        m = p.get("metrics") or {}
        total_views += _as_int(m.get("views"))
        total_engagement += (
            _as_int(m.get("likes"))
            + _as_int(m.get("comments"))
            + _as_int(m.get("saves"))
            + _as_int(m.get("clicks"))
            + _as_int(m.get("shares"))
        )

    return {
        "brand": {
            "name": channels.get("brand", {}).get("name", "Ruella"),
            "handle": channels.get("brand", {}).get("handle", "@ruellaapp"),
            "domain": channels.get("brand", {}).get("domain", "https://ruella.app"),
        },
        "last_synced_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "kpis": {
            "published_count": len(published_all),
            "scheduled_count": len(scheduled_all),
            "pending_local_count": pending_local,
            "total_views_impressions": total_views,
            "total_engagement": total_engagement,
            "failed_count": len(z.get("failed", [])),
        },
        "channels": {
            "pinterest": {
                "status": z.get("status", "unknown"),
                "username": z.get("username", "@ruellaapp"),
                "boards_count": z.get("boards_count", 0),
                "error": z.get("error", ""),
            },
            "instagram": {
                "status": ig.get("status", "unknown"),
                "username": (ig.get("profile") or {}).get("username", "@ruellaapp"),
                "followers_count": (ig.get("profile") or {}).get("followers_count", 0),
                "media_count": (ig.get("profile") or {}).get("media_count", 0),
                "insights_available": bool(ig.get("insights_available")),
                "insights_note": ig.get("insights_note", ""),
                "error": ig.get("error", ""),
            },
            "youtube": {
                "status": yt.get("status", "unknown"),
                "handle": channels.get("youtube", {}).get("handle", "@ruellaapp"),
                "channel_title": (yt.get("channel") or {}).get("title", ""),
                "subscribers": (yt.get("channel") or {}).get("subscribers", 0),
                "action": yt.get("action", ""),
                "error": yt.get("error", ""),
            },
            "tiktok": {
                "status": tiktok_state,
                "note": tiktok_cfg.get("note", "Deferred pending phone number release"),
            },
        },
        "scheduled": scheduled_all,
        "published": published_all,
        "failed": z.get("failed", []),
        "weeks": weeks,
    }


DASHBOARD_HTML = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ruella · Content Factory</title>
<style>
@font-face { font-family:'Playfair Display'; src:url('/fonts/PlayfairDisplay-Variable.ttf') format('truetype'); font-weight:400 800; font-style:normal; }
@font-face { font-family:'Playfair Display'; src:url('/fonts/PlayfairDisplay-Italic-Variable.ttf') format('truetype'); font-weight:400 800; font-style:italic; }
@font-face { font-family:'Plus Jakarta Sans'; src:url('/fonts/PlusJakartaSans-Variable.ttf') format('truetype'); font-weight:300 800; font-style:normal; }
:root {
  --bg:#FAF8F4; --card:#FFFFFF; --well:#ECE7DE; --subtle:#F2EEE7;
  --border:#E2DDD3; --ink:#1A1918; --muted:#6C665E; --accent:#B5654D;
  --accent-soft:rgba(181,101,77,0.12); --sage:#4F7A5B; --sage-soft:rgba(79,122,91,0.12);
  --ochre:#A67428; --ochre-soft:rgba(166,116,40,0.12); --gold:#A68A5B;
}
* { box-sizing:border-box; margin:0; padding:0; }
body { font-family:'Plus Jakarta Sans',system-ui,sans-serif; background:var(--bg); color:var(--ink); min-height:100vh; }
.wrap { max-width:1240px; margin:0 auto; padding:28px 28px 64px; }
header { display:flex; align-items:center; justify-content:space-between; gap:16px; flex-wrap:wrap; padding-bottom:20px; border-bottom:1px solid var(--border); }
.brand { display:flex; align-items:center; gap:12px; }
.brand img { width:36px; height:36px; object-fit:contain; }
.brand-title { font-family:'Playfair Display',Georgia,serif; font-size:26px; font-weight:600; letter-spacing:-0.02em; line-height:1.05; }
.brand-sub { font-size:11px; letter-spacing:0.18em; text-transform:uppercase; color:var(--accent); font-weight:600; margin-top:2px; }
.header-right { display:flex; align-items:center; gap:12px; flex-wrap:wrap; }
.sync-note { font-size:12px; color:var(--muted); }
button.refresh {
  background:var(--ink); color:#FAF8F4; border:none; padding:9px 16px; border-radius:6px;
  font-family:inherit; font-size:13px; font-weight:600; cursor:pointer;
}
button.refresh:hover { background:#302C29; }
button.refresh:disabled { opacity:0.55; cursor:wait; }
.pills { display:flex; gap:10px; flex-wrap:wrap; margin:18px 0 22px; }
.pill {
  display:flex; align-items:center; gap:8px; background:var(--card); border:1px solid var(--border);
  border-radius:6px; padding:8px 13px; font-size:12.5px; color:var(--ink);
}
.dot { width:8px; height:8px; border-radius:50%; background:var(--muted); flex-shrink:0; }
.dot.ok { background:var(--sage); }
.dot.wait { background:var(--ochre); }
.dot.err { background:#B33A3A; }
.pill small { color:var(--muted); font-size:11.5px; }
.kpis { display:grid; grid-template-columns:repeat(auto-fit,minmax(200px,1fr)); gap:14px; margin-bottom:26px; }
.kpi { background:var(--card); border:1px solid var(--border); border-radius:8px; padding:18px 20px; }
.kpi-label { font-size:10.5px; letter-spacing:0.16em; text-transform:uppercase; color:var(--muted); font-weight:600; }
.kpi-val { font-family:'Playfair Display',Georgia,serif; font-size:38px; font-weight:500; margin-top:6px; font-variant-numeric:tabular-nums; }
.kpi-sub { font-size:12px; color:var(--muted); margin-top:4px; }
.tabs { display:flex; gap:26px; border-bottom:1px solid var(--border); margin-bottom:22px; }
.tab {
  background:none; border:none; border-bottom:2px solid transparent; padding:0 0 12px;
  font-family:inherit; font-size:14px; font-weight:600; color:var(--muted); cursor:pointer;
}
.tab.active { color:var(--ink); border-bottom-color:var(--accent); }
.panel { display:none; }
.panel.active { display:block; }
.grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(300px,1fr)); gap:18px; }
.card { background:var(--card); border:1px solid var(--border); border-radius:8px; overflow:hidden; display:flex; flex-direction:column; }
.thumb-wrap { width:100%; height:240px; background:var(--well); display:flex; align-items:center; justify-content:center; overflow:hidden; border-bottom:1px solid var(--border); }
.thumb-wrap img, .thumb-wrap video { width:100%; height:100%; object-fit:contain; background:var(--well); }
.card-body { padding:14px 16px 16px; display:flex; flex-direction:column; gap:8px; flex:1; }
.meta-row { display:flex; align-items:center; justify-content:space-between; gap:8px; flex-wrap:wrap; }
.tag { font-size:10.5px; letter-spacing:0.12em; text-transform:uppercase; font-weight:700; padding:3px 8px; border-radius:4px; background:var(--subtle); color:var(--ink); }
.tag.published { background:var(--sage-soft); color:var(--sage); }
.tag.scheduled, .tag.queued_local { background:var(--accent-soft); color:var(--accent); }
.tag.pending, .tag.needs_oauth, .tag.unlisted { background:var(--ochre-soft); color:var(--ochre); }
.tag.deferred { background:var(--subtle); color:var(--muted); }
.card-title { font-family:'Playfair Display',Georgia,serif; font-size:19px; font-weight:600; line-height:1.2; }
.card-text { font-size:12.5px; color:var(--muted); line-height:1.45; }
.metrics { display:flex; gap:14px; flex-wrap:wrap; padding-top:8px; margin-top:auto; border-top:1px solid var(--border); font-size:12px; color:var(--muted); }
.metrics b { color:var(--ink); font-weight:600; }
.ext-link { color:var(--accent); font-size:12.5px; font-weight:600; text-decoration:none; }
.ext-link:hover { text-decoration:underline; }
.note-banner {
  background:var(--subtle); border:1px solid var(--border); border-left:3px solid var(--gold);
  border-radius:6px; padding:11px 14px; font-size:12.5px; color:var(--muted); margin-bottom:16px;
}
.week-head { font-family:'Playfair Display',Georgia,serif; font-size:22px; margin:20px 0 12px; }
.strip { display:flex; gap:8px; overflow-x:auto; padding:10px; background:var(--well); border-bottom:1px solid var(--border); }
.strip img { height:180px; border-radius:4px; border:1px solid var(--border); flex-shrink:0; }
.empty { background:var(--card); border:1px solid var(--border); border-radius:8px; padding:40px 24px; text-align:center; color:var(--muted); }
code { font-family:ui-monospace,SFMono-Regular,monospace; font-size:12px; background:var(--well); padding:2px 6px; border-radius:4px; color:var(--ink); }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div class="brand">
      <img src="/branding/ruella_monogram_ink_transparent.png" alt="Ruella">
      <div>
        <div class="brand-title">Ruella Content Factory</div>
        <div class="brand-sub">@ruellaapp · Local Dashboard</div>
      </div>
    </div>
    <div class="header-right">
      <span class="sync-note" id="sync-note">Loading…</span>
      <button class="refresh" id="refresh-btn">Refresh</button>
    </div>
  </header>

  <div class="pills" id="channel-pills"></div>
  <div class="kpis" id="kpi-grid"></div>

  <div class="tabs">
    <button class="tab active" data-tab="scheduled">Scheduled Queue</button>
    <button class="tab" data-tab="published">Published &amp; Performance</button>
    <button class="tab" data-tab="batches">Factory Batches</button>
  </div>

  <div class="panel active" id="panel-scheduled"></div>
  <div class="panel" id="panel-published"></div>
  <div class="panel" id="panel-batches"></div>
</div>
<script>
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fmtDate = (iso) => {
  if (!iso) return '—';
  const d = new Date(iso);
  if (isNaN(d)) return esc(iso);
  return d.toLocaleString(undefined, { month:'short', day:'numeric', hour:'2-digit', minute:'2-digit' });
};
document.querySelectorAll('.tab').forEach(btn => {
  btn.addEventListener('click', () => {
    document.querySelectorAll('.tab').forEach(b => b.classList.remove('active'));
    document.querySelectorAll('.panel').forEach(p => p.classList.remove('active'));
    btn.classList.add('active');
    document.getElementById('panel-' + btn.dataset.tab).classList.add('active');
  });
});

function render(data) {
  document.getElementById('sync-note').textContent = 'Synced ' + fmtDate(data.last_synced_utc);
  const ch = data.channels;
  const pillData = [
    { name:'Pinterest', cls: ch.pinterest.status === 'ok' ? 'ok' : 'err', sub: ch.pinterest.status === 'ok' ? `${ch.pinterest.boards_count} boards · Zernio` : (ch.pinterest.error || ch.pinterest.status) },
    { name:'Instagram', cls: ch.instagram.status === 'ok' ? 'ok' : 'err', sub: ch.instagram.status === 'ok' ? `${ch.instagram.media_count} posts · ${ch.instagram.followers_count} followers` : (ch.instagram.error || ch.instagram.status) },
    { name:'YouTube Shorts', cls: ch.youtube.status === 'ok' ? 'ok' : (ch.youtube.status === 'needs_oauth' ? 'wait' : 'err'), sub: ch.youtube.status === 'ok' ? `${ch.youtube.channel_title} · ${ch.youtube.subscribers} subs` : 'Run youtube_auth.py' },
    { name:'TikTok', cls: ch.tiktok.status === 'enabled' ? 'ok' : '', sub: ch.tiktok.status === 'enabled' ? 'Connected (Zernio 2/2)' : 'Deferred ~30d (Slot 2/2)' },
  ];
  document.getElementById('channel-pills').innerHTML = pillData.map(p =>
    `<div class="pill"><span class="dot ${p.cls}"></span><strong>${esc(p.name)}</strong><small>${esc(p.sub)}</small></div>`
  ).join('');

  const k = data.kpis;
  const kpis = [
    ['Published Live', k.published_count, 'Pinterest + Instagram + YouTube'],
    ['Scheduled Queue', k.scheduled_count, 'Upcoming auto-posts'],
    ['Views / Impressions', k.total_views_impressions.toLocaleString(), 'Combined across channels'],
    ['Total Engagement', k.total_engagement.toLocaleString(), 'Likes, comments, saves & clicks'],
  ];
  document.getElementById('kpi-grid').innerHTML = kpis.map(([lbl, val, sub]) =>
    `<div class="kpi"><div class="kpi-label">${esc(lbl)}</div><div class="kpi-val">${esc(val)}</div><div class="kpi-sub">${esc(sub)}</div></div>`
  ).join('');

  // Scheduled Queue
  const schedEl = document.getElementById('panel-scheduled');
  if (!data.scheduled.length) {
    schedEl.innerHTML = `<div class="empty">No posts currently scheduled. ${k.pending_local_count ? `You have ${k.pending_local_count} local item(s) waiting in Factory Batches.` : ''}</div>`;
  } else {
    schedEl.innerHTML = `<div class="grid">${data.scheduled.map(p => `
      <div class="card">
        <div class="thumb-wrap">${p.thumb_url ? `<img src="${esc(p.thumb_url)}" alt="">` : '<span class="card-text">No preview</span>'}</div>
        <div class="card-body">
          <div class="meta-row"><span class="tag ${esc(p.status === 'queued_local' ? 'queued_local' : 'scheduled')}">${esc(p.platform)} · ${p.status === 'queued_local' ? 'auto-queued' : 'scheduled'}</span><span class="card-text">${fmtDate(p.scheduled_for)}</span></div>
          <div class="card-title">${esc(p.title)}</div>
          ${p.board ? `<div class="card-text">Board: <b>${esc(p.board)}</b></div>` : ''}
          <div class="card-text">${esc(p.caption)}</div>
        </div>
      </div>`).join('')}</div>`;
  }

  // Published & Performance
  const pubEl = document.getElementById('panel-published');
  let pubNotes = '';
  if (ch.instagram.status === 'ok' && !ch.instagram.insights_available && ch.instagram.insights_note) {
    pubNotes += `<div class="note-banner">Instagram: ${esc(ch.instagram.insights_note)} Likes &amp; comments are live.</div>`;
  }
  if (ch.youtube.status === 'needs_oauth') {
    pubNotes += `<div class="note-banner">YouTube Shorts is ready for 1-time auth: <code>${esc(ch.youtube.action)}</code></div>`;
  }
  if (!data.published.length) {
    pubEl.innerHTML = pubNotes + `<div class="empty">No published posts detected yet.</div>`;
  } else {
    pubEl.innerHTML = pubNotes + `<div class="grid">${data.published.map(p => {
      const m = p.metrics || {};
      return `<div class="card">
        <div class="thumb-wrap">${p.thumb_url ? `<img src="${esc(p.thumb_url)}" alt="">` : '<span class="card-text">No preview</span>'}</div>
        <div class="card-body">
          <div class="meta-row"><span class="tag published">${esc(p.platform)}${p.media_type ? ' · ' + esc(p.media_type) : ''}</span><span class="card-text">${fmtDate(p.published_at)}</span></div>
          <div class="card-title">${esc(p.title)}</div>
          ${p.board ? `<div class="card-text">Board: <b>${esc(p.board)}</b></div>` : ''}
          ${p.post_url ? `<a class="ext-link" href="${esc(p.post_url)}" target="_blank" rel="noopener">Open live post →</a>` : ''}
          <div class="metrics">
            <span>Views <b>${m.views || 0}</b></span>
            <span>Likes <b>${m.likes || 0}</b></span>
            <span>Comments <b>${m.comments || 0}</b></span>
            <span>Saves <b>${m.saves || 0}</b></span>
            <span>Clicks <b>${m.clicks || 0}</b></span>
          </div>
        </div>
      </div>`;
    }).join('')}</div>`;
  }

  // Local Factory Batches
  const batchEl = document.getElementById('panel-batches');
  if (!data.weeks.length) {
    batchEl.innerHTML = `<div class="empty">No local rendered batches found under <code>build/marketing/weeks/</code>.</div>`;
  } else {
    batchEl.innerHTML = data.weeks.map(w => `
      <div class="week-head">Batch: ${esc(w.week)}</div>
      <div class="grid">${w.items.map(it => {
        let media = '';
        if (it.kind === 'carousel') {
          media = `<div class="strip">${it.media_urls.map(u => `<img src="${esc(u)}" alt="">`).join('')}</div>`;
        } else if (it.kind === 'reel') {
          media = `<div class="thumb-wrap"><video controls poster="${esc(it.thumb_url || '')}" src="${esc(it.media_urls[0] || '')}"></video></div>`;
        } else {
          media = `<div class="thumb-wrap"><img src="${esc(it.media_urls[0] || '')}" alt=""></div>`;
        }
        const badges = it.states.map(s => `<span class="tag ${esc(s.state)}">${esc(s.platform)}: ${esc(s.state)}</span>`).join(' ');
        const liveLinks = it.states.filter(s => s.url).map(s => `<a class="ext-link" href="${esc(s.url)}" target="_blank" rel="noopener">View on ${esc(s.platform)} →</a>`).join(' · ');
        return `<div class="card">${media}<div class="card-body">
          <div class="meta-row">${badges}</div>
          <div class="card-title">${esc(it.title)}</div>
          ${it.board ? `<div class="card-text">Board: <b>${esc(it.board)}</b></div>` : ''}
          ${it.schedule ? `<div class="card-text">Target slot: ${fmtDate(it.schedule)}</div>` : ''}
          ${liveLinks ? `<div style="margin-top:auto;padding-top:6px;">${liveLinks}</div>` : ''}
        </div></div>`;
      }).join('')}</div>
    `).join('');
  }
}

async function loadData(force = false) {
  const btn = document.getElementById('refresh-btn');
  btn.disabled = true;
  try {
    const res = await fetch('/api/dashboard' + (force ? '?force=1' : ''));
    const data = await res.json();
    render(data);
  } catch (e) {
    document.getElementById('sync-note').textContent = 'Refresh failed';
  } finally {
    btn.disabled = false;
  }
}
document.getElementById('refresh-btn').addEventListener('click', () => loadData(true));
loadData(false);
</script>
</body>
</html>
"""


def make_handler(
    channels_path: pathlib.Path,
    creds_dir: pathlib.Path,
    weeks_dir: pathlib.Path,
    cache_ttl: float = 60.0,
) -> type[http.server.BaseHTTPRequestHandler]:
    cache_lock = threading.Lock()
    cache: dict[str, Any] = {"ts": 0.0, "data": None}

    def get_data(force: bool = False) -> dict[str, Any]:
        with cache_lock:
            now = time.monotonic()
            if not force and cache["data"] is not None and (now - cache["ts"]) < cache_ttl:
                return cache["data"]
        fresh = collect_dashboard_data(
            channels_path=channels_path,
            creds_dir=creds_dir,
            weeks_dir=weeks_dir,
        )
        with cache_lock:
            cache["ts"] = time.monotonic()
            cache["data"] = fresh
        return fresh

    class DashboardHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:
            return

        def _send_bytes(self, status: int, body: bytes, content_type: str) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            try:
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError):
                return

        def _serve_file(self, base_dir: pathlib.Path, rel_path: str) -> None:
            resolved = _safe_resolve_under(base_dir, rel_path)
            if resolved is None:
                self._send_bytes(403, b"Forbidden or not found", "text/plain; charset=utf-8")
                return
            mime, _ = mimetypes.guess_type(str(resolved))
            ctype = mime or "application/octet-stream"
            data = resolved.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Accept-Ranges", "bytes")
            self.end_headers()
            try:
                self.wfile.write(data)
            except (BrokenPipeError, ConnectionResetError):
                return

        def do_GET(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path
            qs = urllib.parse.parse_qs(parsed.query)
            if path == "/" or path == "/index.html":
                self._send_bytes(200, DASHBOARD_HTML.encode("utf-8"), "text/html; charset=utf-8")
                return
            if path == "/api/dashboard":
                force = qs.get("force", ["0"])[0] == "1"
                payload = json.dumps(get_data(force=force), ensure_ascii=False).encode("utf-8")
                self._send_bytes(200, payload, "application/json; charset=utf-8")
                return
            if path.startswith("/media/"):
                self._serve_file(weeks_dir, path[len("/media/") :])
                return
            if path.startswith("/branding/"):
                self._serve_file(BRANDING_DIR, path[len("/branding/") :])
                return
            if path.startswith("/fonts/"):
                self._serve_file(FONTS_DIR, path[len("/fonts/") :])
                return
            self._send_bytes(404, b"Not found", "text/plain; charset=utf-8")

    return DashboardHandler


class _ReusableHTTPServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True


def main() -> None:
    parser = argparse.ArgumentParser(description="Run Ruella's local Content Factory dashboard.")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8787)
    parser.add_argument("--channels", type=pathlib.Path, default=DEFAULT_CHANNELS)
    parser.add_argument("--creds-dir", type=pathlib.Path, default=DEFAULT_CREDS_DIR)
    parser.add_argument("--weeks-dir", type=pathlib.Path, default=DEFAULT_WEEKS_DIR)
    args = parser.parse_args()

    handler = make_handler(
        args.channels,
        args.creds_dir.expanduser(),
        args.weeks_dir,
    )
    server = _ReusableHTTPServer((args.host, args.port), handler)
    print(
        f"Ruella Content Factory Dashboard listening on http://{args.host}:{args.port} (local: http://localhost:{args.port})",
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
