#!/usr/bin/env python3
"""Ruella social publisher wired to our live official accounts.

Channels (configured in tools/marketing/channels.json; secrets strictly in
~/.config/ruella/social/ with chmod 600 — NEVER printed, logged, or committed):
  - Pinterest (LIVE via Zernio API v1 — Slot 1/2)
  - Instagram (LIVE via Direct Meta Graph API v22.0 on graph.facebook.com)
  - YouTube Shorts (Direct YouTube Data API v3; 1-time OAuth via youtube_auth.py)
  - TikTok (DEFERRED ~30 days — Zernio Slot 2/2 ready, toggle enabled=true)

Defaults to --dry-run unless --publish or --check-auth is explicitly passed.

Usage:
    python3 tools/marketing/publish.py --check-auth
    python3 tools/marketing/publish.py --manifest build/marketing/weeks/sample-week/out/manifest_rendered.json --dry-run
    python3 tools/marketing/publish.py --manifest build/marketing/weeks/sample-week/out/manifest_rendered.json --publish [--platform ...] [--youtube-privacy unlisted|public|private] [--limit N]
"""
from __future__ import annotations

import argparse
import datetime
import json
import mimetypes
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

HERE = pathlib.Path(__file__).resolve().parent
DEFAULT_CHANNELS = HERE / "channels.json"
DEFAULT_CREDS_DIR = pathlib.Path.home() / ".config" / "ruella" / "social"
DEFAULT_CHUNK_SIZE = 10 * 1024 * 1024

_TOKEN_QS_RE = re.compile(r"(access_token=)[^&]+", re.IGNORECASE)


def _redact(text: str) -> str:
    return _TOKEN_QS_RE.sub(r"\1[REDACTED]", text)


def _http_json(
    method: str,
    url: str,
    *,
    headers: dict[str, str] | None = None,
    json_body: dict[str, Any] | None = None,
    form_body: dict[str, str] | None = None,
    timeout: int = 60,
) -> dict[str, Any]:
    hdrs = dict(headers or {})
    data: bytes | None = None
    if json_body is not None:
        data = json.dumps(json_body).encode("utf-8")
        hdrs.setdefault("Content-Type", "application/json")
    elif form_body is not None:
        data = urllib.parse.urlencode(form_body).encode("utf-8")
        hdrs.setdefault("Content-Type", "application/x-www-form-urlencoded")
    req = urllib.request.Request(url, data=data, headers=hdrs, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        body = _redact(e.read().decode("utf-8", errors="replace"))
        raise RuntimeError(
            f"HTTP {e.code} {method} {_redact(url)}: {body[:800]}"
        ) from e


def _http_put_bytes(url: str, payload: bytes, content_type: str, headers: dict[str, str] | None = None) -> None:
    """Raw PUT upload (used for presigned URLs — never sends API bearer tokens)."""
    hdrs = {"Content-Type": content_type, "Content-Length": str(len(payload))}
    if headers:
        hdrs.update(headers)
    req = urllib.request.Request(url, data=payload, headers=hdrs, method="PUT")
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            resp.read()
    except urllib.error.HTTPError as e:
        body = _redact(e.read().decode("utf-8", errors="replace"))
        raise RuntimeError(f"HTTP {e.code} PUT presigned upload: {body[:500]}") from e


def load_channels(channels_path: pathlib.Path = DEFAULT_CHANNELS) -> dict[str, Any]:
    return json.loads(channels_path.read_text(encoding="utf-8"))


def load_json_secret(path: pathlib.Path) -> dict[str, Any]:
    if not path.exists():
        raise FileNotFoundError(f"Credential file missing: {path}")
    return json.loads(path.read_text(encoding="utf-8"))


def load_published_log(log_path: pathlib.Path) -> dict[str, Any]:
    if log_path.exists():
        return json.loads(log_path.read_text(encoding="utf-8"))
    return {}


def save_published_log(log_path: pathlib.Path, data: dict[str, Any]) -> None:
    log_path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


def _guess_content_type(path: pathlib.Path) -> str:
    ext = path.suffix.lower()
    if ext in (".jpg", ".jpeg"):
        return "image/jpeg"
    if ext == ".png":
        return "image/png"
    if ext == ".mp4":
        return "video/mp4"
    guessed, _ = mimetypes.guess_type(str(path))
    return guessed or "application/octet-stream"


def _resolve_pinterest_board_id(item: dict[str, Any], pin_cfg: dict[str, Any]) -> tuple[str, str]:
    boards = pin_cfg.get("boards", {})
    default_key = pin_cfg.get("default_board_key", "smart_closet")
    key = str(item.get("board_key") or default_key)
    entry = boards.get(key) or boards.get(default_key)
    if isinstance(entry, dict):
        return key, str(entry["id"])
    if isinstance(entry, str):
        return key, entry
    raise KeyError(f"Pinterest board key '{key}' not found in channels.json")


def _is_future_iso(iso_ts: str | None) -> bool:
    if not iso_ts:
        return False
    try:
        dt = datetime.datetime.fromisoformat(iso_ts.replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        return dt > datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(minutes=2)
    except ValueError:
        return False


def _format_caption_with_tags(item: dict[str, Any]) -> str:
    caption = str(item.get("caption", "")).strip()
    tags = " ".join(f"#{str(t).lstrip('#')}" for t in item.get("tags", []) if str(t).strip())
    return f"{caption}\n\n{tags}".strip() if tags else caption


def _sanitize_response_summary(platform: str, res: dict[str, Any]) -> dict[str, Any]:
    """Keep only non-sensitive identifiers/URLs inside published_log.json."""
    summary: dict[str, Any] = {"platform": platform}
    post = res.get("post") if isinstance(res.get("post"), dict) else res
    for k in ("id", "_id", "status", "platformPostUrl", "url", "permalink", "media_type"):
        val = post.get(k) or res.get(k)
        if isinstance(val, (str, int, bool)):
            summary[k] = val
    if platform == "youtube" and res.get("id"):
        summary["url"] = f"https://www.youtube.com/shorts/{res['id']}"
        st = res.get("status") if isinstance(res.get("status"), dict) else {}
        if isinstance(st.get("privacyStatus"), str):
            summary["privacyStatus"] = st["privacyStatus"]
        if isinstance(st.get("publishAt"), str):
            summary["publishAt"] = st["publishAt"]
        if st.get("publishAt") and _is_future_iso(str(st.get("publishAt"))):
            summary["status"] = "scheduled"
        elif st.get("privacyStatus") == "public":
            summary["status"] = "published"
        else:
            summary["status"] = str(st.get("privacyStatus") or "uploaded")
    return summary


# ─── Pure Payload Builders (Unit-Testable, Zero Side Effects) ───

def build_zernio_presign_payload(filename: str, content_type: str, size: int) -> dict[str, Any]:
    return {
        "filename": filename,
        "contentType": content_type,
        "size": int(size),
    }


def build_zernio_pinterest_payload(
    item: dict[str, Any],
    account_id: str,
    board_id: str,
    media_url: str,
    *,
    publish_now: bool = False,
) -> dict[str, Any]:
    platform_data: dict[str, Any] = {
        "title": str(item.get("title", ""))[:100],
        "boardId": board_id,
        "link": str(item.get("link", "https://ruella.app")),
    }
    if item.get("alt_text"):
        platform_data["altText"] = str(item["alt_text"])[:500]
    payload: dict[str, Any] = {
        "content": str(item.get("description", ""))[:500],
        "mediaItems": [{"type": "image", "url": media_url}],
        "platforms": [
            {
                "platform": "pinterest",
                "accountId": account_id,
                "platformSpecificData": platform_data,
            }
        ],
    }
    sched = item.get("schedule")
    if not publish_now and _is_future_iso(sched):
        payload["scheduledFor"] = sched
    else:
        payload["publishNow"] = True
    return payload


def build_zernio_tiktok_payload(
    item: dict[str, Any],
    account_id: str,
    media_url: str,
    tiktok_cfg: dict[str, Any],
    *,
    publish_now: bool = False,
) -> dict[str, Any]:
    settings = dict(tiktok_cfg.get("tiktokSettings") or {})
    if not settings:
        settings = {
            "privacy_level": "PUBLIC_TO_EVERYONE",
            "allow_comment": True,
            "allow_duet": True,
            "allow_stitch": True,
            "draft": False,
        }
    payload: dict[str, Any] = {
        "content": _format_caption_with_tags(item)[:2200],
        "mediaItems": [{"type": "video", "url": media_url}],
        "platforms": [
            {
                "platform": "tiktok",
                "accountId": account_id,
                "platformSpecificData": {
                    "tiktokSettings": settings,
                },
            }
        ],
    }
    sched = item.get("schedule")
    if not publish_now and _is_future_iso(sched):
        payload["scheduledFor"] = sched
    else:
        payload["publishNow"] = True
    return payload


def build_instagram_container_params(
    item: dict[str, Any],
    media_url: str,
    *,
    media_kind: str = "IMAGE",
    is_carousel_item: bool = False,
) -> dict[str, str]:
    params: dict[str, str] = {}
    if media_kind == "REELS":
        params["media_type"] = "REELS"
        params["video_url"] = media_url
        params["share_to_feed"] = "true"
    else:
        params["image_url"] = media_url
    if is_carousel_item:
        params["is_carousel_item"] = "true"
    else:
        full_caption = _format_caption_with_tags(item)
        if full_caption:
            params["caption"] = full_caption[:2200]
    return params


def build_youtube_metadata(
    item: dict[str, Any],
    *,
    privacy_status: str = "unlisted",
    category_id: str = "26",
    publish_now: bool = False,
) -> dict[str, Any]:
    title = str(item.get("title", "Ruella")).strip()
    if "#shorts" not in title.lower():
        title = f"{title} #Shorts"
    tags = [str(t).lstrip("#") for t in item.get("tags", []) if str(t).strip()]
    if "Shorts" not in tags:
        tags.append("Shorts")
    caption = str(item.get("caption", "")).strip()
    description = f"{caption}\n\nTry Ruella: https://ruella.app".strip()
    status_obj: dict[str, Any] = {
        "privacyStatus": privacy_status,
        "selfDeclaredMadeForKids": False,
    }
    sched = item.get("schedule")
    if not publish_now and privacy_status == "public" and _is_future_iso(sched):
        dt = datetime.datetime.fromisoformat(str(sched).replace("Z", "+00:00"))
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        status_obj["privacyStatus"] = "private"
        status_obj["publishAt"] = dt.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    return {
        "snippet": {
            "title": title[:100],
            "description": description[:5000],
            "tags": tags[:15],
            "categoryId": category_id,
            "defaultLanguage": str(item.get("lang", "en")),
        },
        "status": status_obj,
    }


def compute_tiktok_chunks(
    file_size: int,
    chunk_size: int = DEFAULT_CHUNK_SIZE,
) -> list[tuple[int, int]]:
    """Return inclusive (start, end) byte ranges for chunked video uploads."""
    if file_size <= 0:
        raise ValueError("file_size must be positive")
    if file_size <= chunk_size:
        return [(0, file_size - 1)]
    ranges: list[tuple[int, int]] = []
    for i in range(file_size // chunk_size):
        start = i * chunk_size
        ranges.append((start, start + chunk_size - 1))
    if file_size % chunk_size != 0:
        last_start, _ = ranges[-1]
        ranges[-1] = (last_start, file_size - 1)
    return ranges


# ─── Live Media Hosting & API Helpers ───

def _upload_via_zernio_presign(
    local_path: pathlib.Path,
    zernio_cfg: dict[str, Any],
    creds_dir: pathlib.Path,
) -> str:
    api_base = zernio_cfg["api_base"].rstrip("/")
    api_key = load_json_secret(creds_dir / zernio_cfg.get("credentials_file", "zernio.json"))["api_key"]
    data = local_path.read_bytes()
    content_type = _guess_content_type(local_path)
    presign = _http_json(
        "POST",
        f"{api_base}/media/presign",
        headers={"Authorization": f"Bearer {api_key}"},
        json_body=build_zernio_presign_payload(local_path.name, content_type, len(data)),
    )
    upload_url = presign["uploadUrl"]
    public_url = presign["publicUrl"]
    # IMPORTANT: never pass Zernio Authorization header to the presigned storage PUT.
    _http_put_bytes(upload_url, data, content_type)
    return str(public_url)


def _upload_to_gcs_public(local_path: pathlib.Path, ig_cfg: dict[str, Any], key_suffix: str) -> str:
    bucket = ig_cfg.get("public_media_bucket", "").rstrip("/")
    base_url = ig_cfg.get("public_media_base_url", "").rstrip("/")
    if not bucket or not base_url:
        raise RuntimeError(
            "instagram.media_host='gcs_public' requires public_media_bucket and public_media_base_url in channels.json"
        )
    dest = f"{bucket}/{key_suffix}"
    subprocess.run(["gcloud", "storage", "cp", str(local_path), dest], check=True)
    return f"{base_url}/{key_suffix}"


def _host_public_media(
    local_path: pathlib.Path,
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
    key_suffix: str,
) -> str:
    ig_cfg = channels["instagram"]
    mode = ig_cfg.get("media_host", "zernio_presign")
    if mode == "gcs_public":
        return _upload_to_gcs_public(local_path, ig_cfg, key_suffix)
    return _upload_via_zernio_presign(local_path, channels["zernio"], creds_dir)


def _publish_pinterest_zernio(
    item: dict[str, Any],
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
    *,
    publish_now: bool = False,
) -> dict[str, Any]:
    z_cfg = channels["zernio"]
    p_cfg = channels["pinterest"]
    api_base = z_cfg["api_base"].rstrip("/")
    api_key = load_json_secret(creds_dir / z_cfg.get("credentials_file", "zernio.json"))["api_key"]
    _, board_id = _resolve_pinterest_board_id(item, p_cfg)
    media_url = _upload_via_zernio_presign(pathlib.Path(item["file"]), z_cfg, creds_dir)
    payload = build_zernio_pinterest_payload(
        item, p_cfg["account_id"], board_id, media_url, publish_now=publish_now
    )
    return _http_json(
        "POST",
        f"{api_base}/posts",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Idempotency-Key": f"ruella-pin-{item['id']}",
        },
        json_body=payload,
    )


def _publish_tiktok_zernio(
    item: dict[str, Any],
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
    *,
    publish_now: bool = False,
) -> dict[str, Any]:
    z_cfg = channels["zernio"]
    t_cfg = channels["tiktok"]
    api_base = z_cfg["api_base"].rstrip("/")
    api_key = load_json_secret(creds_dir / z_cfg.get("credentials_file", "zernio.json"))["api_key"]
    media_url = _upload_via_zernio_presign(pathlib.Path(item["file"]), z_cfg, creds_dir)
    payload = build_zernio_tiktok_payload(
        item, t_cfg["account_id"], media_url, t_cfg, publish_now=publish_now
    )
    return _http_json(
        "POST",
        f"{api_base}/posts",
        headers={
            "Authorization": f"Bearer {api_key}",
            "Idempotency-Key": f"ruella-tt-{item['id']}",
        },
        json_body=payload,
    )


def _ig_wait_container(api_base: str, creation_id: str, token: str) -> None:
    url = (
        f"{api_base}/{creation_id}"
        f"?fields=status_code,status&access_token={urllib.parse.quote(token)}"
    )
    for _ in range(30):
        res = _http_json("GET", url)
        status = res.get("status_code", "")
        if status == "FINISHED":
            return
        if status in ("ERROR", "EXPIRED"):
            raise RuntimeError(f"IG container {creation_id} failed: {res.get('status', status)}")
        time.sleep(3)
    raise RuntimeError(f"IG container {creation_id} timed out waiting for FINISHED.")


def _ig_fetch_permalink(api_base: str, media_id: str, token: str) -> dict[str, Any]:
    try:
        url = (
            f"{api_base}/{media_id}"
            f"?fields=id,permalink,media_type,timestamp&access_token={urllib.parse.quote(token)}"
        )
        return _http_json("GET", url, timeout=20)
    except Exception:
        return {"id": media_id}


def _publish_instagram_carousel(
    item: dict[str, Any],
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
) -> dict[str, Any]:
    ig_cfg = channels["instagram"]
    api_base = ig_cfg["api_base"].rstrip("/")
    ig_id = ig_cfg["ig_user_id"]
    token = load_json_secret(creds_dir / ig_cfg.get("credentials_file", "instagram.json"))["access_token"]
    child_ids: list[str] = []
    for i, fpath in enumerate(item["files"], start=1):
        p = pathlib.Path(fpath)
        media_url = _host_public_media(p, channels, creds_dir, f"{item['id']}/slide-{i:02d}{p.suffix}")
        params = build_instagram_container_params(
            item, media_url, media_kind="IMAGE", is_carousel_item=True
        )
        params["access_token"] = token
        res = _http_json("POST", f"{api_base}/{ig_id}/media", form_body=params)
        _ig_wait_container(api_base, res["id"], token)
        child_ids.append(res["id"])
    parent = _http_json(
        "POST",
        f"{api_base}/{ig_id}/media",
        form_body={
            "media_type": "CAROUSEL",
            "children": ",".join(child_ids),
            "caption": _format_caption_with_tags(item)[:2200],
            "access_token": token,
        },
    )
    _ig_wait_container(api_base, parent["id"], token)
    pub = _http_json(
        "POST",
        f"{api_base}/{ig_id}/media_publish",
        form_body={"creation_id": parent["id"], "access_token": token},
    )
    media_id = pub.get("id")
    if media_id:
        meta = _ig_fetch_permalink(api_base, str(media_id), token)
        pub.update({k: v for k, v in meta.items() if k in ("permalink", "media_type", "timestamp")})
    return pub


def _publish_instagram_reel(
    item: dict[str, Any],
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
) -> dict[str, Any]:
    ig_cfg = channels["instagram"]
    api_base = ig_cfg["api_base"].rstrip("/")
    ig_id = ig_cfg["ig_user_id"]
    token = load_json_secret(creds_dir / ig_cfg.get("credentials_file", "instagram.json"))["access_token"]
    p = pathlib.Path(item["file"])
    video_url = _host_public_media(p, channels, creds_dir, f"{item['id']}/{p.name}")
    params = build_instagram_container_params(item, video_url, media_kind="REELS")
    params["access_token"] = token
    res = _http_json("POST", f"{api_base}/{ig_id}/media", form_body=params)
    _ig_wait_container(api_base, res["id"], token)
    pub = _http_json(
        "POST",
        f"{api_base}/{ig_id}/media_publish",
        form_body={"creation_id": res["id"], "access_token": token},
    )
    media_id = pub.get("id")
    if media_id:
        meta = _ig_fetch_permalink(api_base, str(media_id), token)
        pub.update({k: v for k, v in meta.items() if k in ("permalink", "media_type", "timestamp")})
    return pub


def _refresh_youtube_access_token(yt_cfg: dict[str, Any], creds_dir: pathlib.Path) -> str:
    cs_path = creds_dir / yt_cfg.get("client_secret_file", "youtube_client_secret.json")
    tk_path = creds_dir / yt_cfg.get("token_file", "youtube_token.json")
    if not tk_path.exists():
        raise RuntimeError(
            f"YouTube token file missing ({tk_path}). Run: python3 tools/marketing/youtube_auth.py"
        )
    installed = load_json_secret(cs_path)["installed"]
    tok_saved = load_json_secret(tk_path)
    tok = _http_json(
        "POST",
        installed.get("token_uri", "https://oauth2.googleapis.com/token"),
        form_body={
            "client_id": installed["client_id"],
            "client_secret": installed["client_secret"],
            "refresh_token": tok_saved["refresh_token"],
            "grant_type": "refresh_token",
        },
    )
    return str(tok["access_token"])


def _publish_youtube_short(
    item: dict[str, Any],
    channels: dict[str, Any],
    creds_dir: pathlib.Path,
    *,
    privacy_status: str,
    publish_now: bool = False,
) -> dict[str, Any]:
    yt_cfg = channels["youtube"]
    access_token = _refresh_youtube_access_token(yt_cfg, creds_dir)
    video_bytes = pathlib.Path(item["file"]).read_bytes()
    meta = build_youtube_metadata(
        item,
        privacy_status=privacy_status,
        category_id=str(yt_cfg.get("category_id", "26")),
        publish_now=publish_now,
    )
    init_req = urllib.request.Request(
        "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status",
        data=json.dumps(meta).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {access_token}",
            "Content-Type": "application/json; charset=UTF-8",
            "X-Upload-Content-Length": str(len(video_bytes)),
            "X-Upload-Content-Type": "video/mp4",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(init_req, timeout=60) as resp:
            upload_url = resp.headers["Location"]
    except urllib.error.HTTPError as e:
        raise RuntimeError(
            f"YouTube upload init failed (HTTP {e.code})"
        ) from e
    put_req = urllib.request.Request(
        upload_url,
        data=video_bytes,
        headers={
            "Content-Type": "video/mp4",
            "Content-Length": str(len(video_bytes)),
        },
        method="PUT",
    )
    try:
        with urllib.request.urlopen(put_req, timeout=180) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"YouTube video upload failed (HTTP {e.code})") from e


# ─── Read-Only Auth Health Check (Zero Secrets Printed) ───

def check_auth(channels: dict[str, Any], creds_dir: pathlib.Path) -> dict[str, str]:
    status: dict[str, str] = {}

    # 1. Zernio + Pinterest
    try:
        z_cfg = channels["zernio"]
        p_cfg = channels["pinterest"]
        api_key = load_json_secret(creds_dir / z_cfg.get("credentials_file", "zernio.json"))["api_key"]
        api_base = z_cfg["api_base"].rstrip("/")
        accts = _http_json(
            "GET",
            f"{api_base}/accounts",
            headers={"Authorization": f"Bearer {api_key}"},
            timeout=20,
        )
        rows = accts.get("accounts") if isinstance(accts, dict) else accts
        pin_match = [a for a in (rows or []) if (a.get("_id") or a.get("id")) == p_cfg["account_id"]]
        boards_res = _http_json(
            "GET",
            f"{api_base}/accounts/{p_cfg['account_id']}/pinterest-boards",
            headers={"Authorization": f"Bearer {api_key}"},
            timeout=20,
        )
        board_cnt = len(boards_res.get("boards", []))
        if pin_match and pin_match[0].get("isActive"):
            print(f"OK   pinterest (zernio): @{pin_match[0].get('username')} active, {board_cnt} boards")
            status["pinterest"] = "ok"
        else:
            print("WARN pinterest (zernio): configured account not found or inactive")
            status["pinterest"] = "inactive"
    except Exception as e:
        print(f"FAIL pinterest (zernio): {e}")
        status["pinterest"] = "error"

    # 2. Instagram Direct (graph.facebook.com/v22.0)
    try:
        ig_cfg = channels["instagram"]
        token = load_json_secret(creds_dir / ig_cfg.get("credentials_file", "instagram.json"))["access_token"]
        ig_id = ig_cfg["ig_user_id"]
        api_base = ig_cfg["api_base"].rstrip("/")
        prof = _http_json(
            "GET",
            f"{api_base}/{ig_id}?fields=id,username,media_count&access_token={urllib.parse.quote(token)}",
            timeout=20,
        )
        print(f"OK   instagram (meta v22.0): @{prof.get('username')} ({prof.get('id')}), media_count={prof.get('media_count')}")
        status["instagram"] = "ok"
    except Exception as e:
        print(f"FAIL instagram (meta v22.0): {e}")
        status["instagram"] = "error"

    # 3. YouTube Data API v3
    yt_cfg = channels["youtube"]
    cs_path = creds_dir / yt_cfg.get("client_secret_file", "youtube_client_secret.json")
    tk_path = creds_dir / yt_cfg.get("token_file", "youtube_token.json")
    if not cs_path.exists():
        print(f"MISS youtube: client secret not found at {cs_path}")
        status["youtube"] = "missing_client_secret"
    elif not tk_path.exists():
        print("WAIT youtube: client secret ready — run: python3 tools/marketing/youtube_auth.py")
        status["youtube"] = "needs_oauth"
    else:
        try:
            access_token = _refresh_youtube_access_token(yt_cfg, creds_dir)
            ch = _http_json(
                "GET",
                "https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true",
                headers={"Authorization": f"Bearer {access_token}"},
                timeout=20,
            )
            items = ch.get("items") or []
            title = items[0]["snippet"]["title"] if items else "(no channel)"
            cid = items[0]["id"] if items else ""
            print(f"OK   youtube (data v3): {title} ({cid})")
            status["youtube"] = "ok"
        except Exception as e:
            print(f"FAIL youtube (data v3): {e}")
            status["youtube"] = "error"

    # 4. TikTok (Zernio Slot 2/2 toggle)
    t_cfg = channels["tiktok"]
    if t_cfg.get("enabled") and t_cfg.get("account_id"):
        print(f"ON   tiktok (zernio slot 2/2): account_id={t_cfg['account_id']}")
        status["tiktok"] = "enabled"
    else:
        print("OFF  tiktok (zernio slot 2/2): deferred/disabled in channels.json")
        status["tiktok"] = "deferred"

    return status


# ─── Runner ───

def run_publisher(
    manifest_path: pathlib.Path,
    platform: str,
    *,
    channels_path: pathlib.Path = DEFAULT_CHANNELS,
    creds_dir: pathlib.Path = DEFAULT_CREDS_DIR,
    publish: bool = False,
    publish_now: bool = False,
    respect_schedule: bool = False,
    only_due: bool = False,
    continue_on_error: bool = False,
    youtube_privacy: str | None = None,
    limit: int | None = None,
) -> dict[str, Any]:
    channels = load_channels(channels_path)
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    log_path = manifest_path.parent / "published_log.json"
    pub_log = load_published_log(log_path)
    yt_privacy = youtube_privacy or str(channels["youtube"].get("default_privacy", "unlisted"))

    tasks: list[tuple[str, str, dict[str, Any]]] = []
    if platform in ("all", "pinterest"):
        for pin in manifest.get("pins", []):
            tasks.append(("pinterest", "pin", pin))
    if platform in ("all", "instagram"):
        for car in manifest.get("carousels", []):
            tasks.append(("instagram", "carousel", car))
        for reel in manifest.get("reels", []):
            if "instagram" in reel.get("platforms", []):
                tasks.append(("instagram", "reel", reel))
    if platform in ("all", "youtube"):
        for reel in manifest.get("reels", []):
            if "youtube" in reel.get("platforms", []):
                tasks.append(("youtube", "short", reel))
    if platform in ("all", "tiktok"):
        for reel in manifest.get("reels", []):
            if "tiktok" in reel.get("platforms", []):
                tasks.append(("tiktok", "video", reel))

    processed = 0
    skipped = 0
    results: list[dict[str, Any]] = []
    errors: list[dict[str, Any]] = []

    for plat, kind, item in tasks:
        key = f"{plat}:{item['id']}"
        if key in pub_log:
            print(f"SKIP {key} (already published)", flush=True)
            skipped += 1
            continue

        plat_cfg = channels.get(plat, {})
        if plat == "tiktok" and (not plat_cfg.get("enabled") or not plat_cfg.get("account_id")):
            print(f"SKIP {key} (deferred/disabled in channels.json)", flush=True)
            skipped += 1
            continue
        if not plat_cfg.get("enabled", True):
            print(f"SKIP {key} (disabled in channels.json)", flush=True)
            skipped += 1
            continue
        if only_due and not publish_now and _is_future_iso(item.get("schedule")):
            print(f"WAIT {key} (scheduled for {item.get('schedule')})", flush=True)
            skipped += 1
            continue
        if respect_schedule and plat == "instagram" and not publish_now and _is_future_iso(item.get("schedule")):
            print(f"QUEUE {key} (deferred to local dispatcher for {item.get('schedule')})", flush=True)
            skipped += 1
            continue
        if limit is not None and processed >= limit:
            break

        if not publish:
            if plat == "pinterest":
                bkey, bid = _resolve_pinterest_board_id(item, channels["pinterest"])
                preview = build_zernio_pinterest_payload(
                    item,
                    channels["pinterest"]["account_id"],
                    bid,
                    f"https://zernio.media.invalid/{item['id']}.jpg",
                    publish_now=publish_now,
                )
                print(f"DRY  {key} [board={bkey}:{bid}] -> {json.dumps(preview, ensure_ascii=False)[:200]}...", flush=True)
            elif plat == "instagram":
                preview = build_instagram_container_params(
                    item,
                    f"https://zernio.media.invalid/{item['id']}",
                    media_kind="REELS" if kind == "reel" else "IMAGE",
                )
                print(f"DRY  {key} ({kind}, {channels['instagram']['api_base']}) -> {json.dumps(preview, ensure_ascii=False)[:200]}...", flush=True)
            elif plat == "youtube":
                preview = build_youtube_metadata(
                    item,
                    privacy_status=yt_privacy,
                    category_id=str(channels["youtube"].get("category_id", "26")),
                    publish_now=publish_now,
                )
                print(f"DRY  {key} (short, privacy={yt_privacy}) -> {json.dumps(preview, ensure_ascii=False)[:200]}...", flush=True)
            else:
                preview = build_zernio_tiktok_payload(
                    item,
                    channels["tiktok"]["account_id"],
                    f"https://zernio.media.invalid/{item['id']}.mp4",
                    channels["tiktok"],
                    publish_now=publish_now,
                )
                print(f"DRY  {key} (zernio tiktok) -> {json.dumps(preview, ensure_ascii=False)[:200]}...", flush=True)
            results.append({"key": key, "status": "dry_run"})
            processed += 1
            continue

        try:
            if plat == "pinterest":
                res = _publish_pinterest_zernio(item, channels, creds_dir, publish_now=publish_now)
            elif plat == "instagram" and kind == "carousel":
                res = _publish_instagram_carousel(item, channels, creds_dir)
            elif plat == "instagram" and kind == "reel":
                res = _publish_instagram_reel(item, channels, creds_dir)
            elif plat == "youtube":
                res = _publish_youtube_short(
                    item, channels, creds_dir, privacy_status=yt_privacy, publish_now=publish_now
                )
            else:
                res = _publish_tiktok_zernio(item, channels, creds_dir, publish_now=publish_now)
        except Exception as e:
            if not continue_on_error:
                raise
            err_msg = _redact(str(e))
            print(f"ERR  {key}: {err_msg}", flush=True)
            err_obj = {"key": key, "status": "error", "error": err_msg}
            results.append(err_obj)
            errors.append(err_obj)
            continue

        summary = _sanitize_response_summary(plat, res)
        pub_log[key] = {
            "published_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "kind": kind,
            "summary": summary,
        }
        save_published_log(log_path, pub_log)
        print(f"POST {key} ({kind}) OK -> {summary}", flush=True)
        results.append({"key": key, "status": "published", "summary": summary})
        processed += 1

    return {"processed": processed, "skipped": skipped, "results": results, "errors": errors}


def dispatch_due_weeks(
    weeks_dir: pathlib.Path,
    *,
    channels_path: pathlib.Path = DEFAULT_CHANNELS,
    creds_dir: pathlib.Path = DEFAULT_CREDS_DIR,
    publish: bool = False,
    youtube_privacy: str = "public",
) -> dict[str, Any]:
    weeks_checked = 0
    total_processed = 0
    total_skipped = 0
    all_errors: list[dict[str, Any]] = []
    if not weeks_dir.exists():
        return {"weeks_checked": 0, "processed": 0, "skipped": 0, "errors": []}
    for manifest_path in sorted(weeks_dir.glob("*/out/manifest_rendered.json")):
        folder = manifest_path.parent.parent.name
        if not (manifest_path.parent / ".approved").exists():
            print(f"SKIP week {folder} (not approved)", flush=True)
            continue
        weeks_checked += 1
        res = run_publisher(
            manifest_path,
            "all",
            channels_path=channels_path,
            creds_dir=creds_dir,
            publish=publish,
            only_due=True,
            continue_on_error=True,
            youtube_privacy=youtube_privacy,
        )
        total_processed += res["processed"]
        total_skipped += res["skipped"]
        all_errors.extend(res["errors"])
    return {
        "weeks_checked": weeks_checked,
        "processed": total_processed,
        "skipped": total_skipped,
        "errors": all_errors,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Publish Ruella assets via live official APIs.")
    parser.add_argument("--manifest", type=pathlib.Path, help="Rendered manifest_rendered.json")
    parser.add_argument("--channels", type=pathlib.Path, default=DEFAULT_CHANNELS)
    parser.add_argument("--creds-dir", type=pathlib.Path, default=DEFAULT_CREDS_DIR)
    parser.add_argument(
        "--weeks-dir",
        type=pathlib.Path,
        default=HERE.parent.parent / "build" / "marketing" / "weeks",
        help="Root directory of rendered weekly batches for --dispatch-due.",
    )
    parser.add_argument(
        "--platform",
        choices=("all", "pinterest", "instagram", "youtube", "tiktok"),
        default="all",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="Default: print payloads without posting.")
    mode.add_argument("--publish", action="store_true", help="Upload and publish live.")
    mode.add_argument("--check-auth", action="store_true", help="Read-only auth check across all channels.")
    parser.add_argument(
        "--dispatch-due",
        action="store_true",
        help="Dispatch due unpublished items across approved weeks under --weeks-dir.",
    )
    parser.add_argument(
        "--respect-schedule",
        action="store_true",
        help="Defer future-scheduled Instagram items to the local dispatcher.",
    )
    parser.add_argument("--publish-now", action="store_true", help="Ignore future schedule timestamps.")
    parser.add_argument(
        "--youtube-privacy",
        choices=("unlisted", "public", "private"),
        default=None,
        help="Override channels.json youtube.default_privacy",
    )
    parser.add_argument("--limit", type=int, default=None)
    args = parser.parse_args()

    creds_dir = args.creds_dir.expanduser()
    if args.check_auth:
        check_auth(load_channels(args.channels), creds_dir)
        return
    if args.dispatch_due:
        res = dispatch_due_weeks(
            args.weeks_dir,
            channels_path=args.channels,
            creds_dir=creds_dir,
            publish=args.publish,
            youtube_privacy=args.youtube_privacy or "public",
        )
        print(
            f"DISPATCH done: weeks={res['weeks_checked']} processed={res['processed']} "
            f"skipped={res['skipped']} errors={len(res['errors'])}",
            flush=True,
        )
        if res["errors"]:
            sys.exit(1)
        return
    if not args.manifest:
        parser.error("--manifest is required unless --check-auth or --dispatch-due is passed.")
    run_publisher(
        args.manifest,
        args.platform,
        channels_path=args.channels,
        creds_dir=creds_dir,
        publish=args.publish,
        publish_now=args.publish_now,
        respect_schedule=args.respect_schedule,
        youtube_privacy=args.youtube_privacy,
        limit=args.limit,
    )


if __name__ == "__main__":
    main()
