#!/usr/bin/env python3
"""One-time interactive local browser OAuth helper for Ruella YouTube Shorts.

Reads Desktop OAuth client credentials from:
    ~/.config/ruella/social/youtube_client_secret.json

Saves refreshable OAuth tokens (chmod 600) to:
    ~/.config/ruella/social/youtube_token.json

Never prints client secrets, authorization codes, or tokens.

Usage:
    python3 tools/marketing/youtube_auth.py [--creds-dir ~/.config/ruella/social] [--no-browser]
"""
from __future__ import annotations

import argparse
import html
import http.server
import json
import os
import pathlib
import secrets
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from typing import Any

DEFAULT_CREDS_DIR = pathlib.Path.home() / ".config" / "ruella" / "social"
DEFAULT_SCOPES = (
    "https://www.googleapis.com/auth/youtube.upload",
    "https://www.googleapis.com/auth/youtube.readonly",
)


def load_installed_client(client_secret_path: pathlib.Path) -> dict[str, Any]:
    if not client_secret_path.exists():
        raise SystemExit(f"YouTube client secret file not found: {client_secret_path}")
    data = json.loads(client_secret_path.read_text(encoding="utf-8"))
    installed = data.get("installed")
    if not isinstance(installed, dict):
        raise SystemExit(
            f"Expected 'installed' Desktop OAuth client in {client_secret_path}"
        )
    for key in ("client_id", "client_secret", "auth_uri", "token_uri"):
        if not installed.get(key):
            raise SystemExit(f"Missing '{key}' in {client_secret_path}")
    return installed


def build_auth_url(
    client: dict[str, Any],
    redirect_uri: str,
    state: str,
    scopes: tuple[str, ...] = DEFAULT_SCOPES,
) -> str:
    params = {
        "client_id": client["client_id"],
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "scope": " ".join(scopes),
        "access_type": "offline",
        "prompt": "select_account consent",
        "state": state,
    }
    return f"{client['auth_uri']}?{urllib.parse.urlencode(params)}"


def save_token_file(token_path: pathlib.Path, token_data: dict[str, Any]) -> None:
    token_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(token_path.parent, 0o700)
    except OSError:
        pass
    expires_in = int(token_data.get("expires_in", 3600))
    payload = {
        "access_token": token_data.get("access_token", ""),
        "refresh_token": token_data.get("refresh_token", ""),
        "token_type": token_data.get("token_type", "Bearer"),
        "scope": token_data.get("scope", " ".join(DEFAULT_SCOPES)),
        "expires_at": int(time.time()) + expires_in,
        "token_uri": token_data.get("token_uri", "https://oauth2.googleapis.com/token"),
    }
    tmp = token_path.with_suffix(".json.tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, indent=2)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise
    os.replace(tmp, token_path)
    os.chmod(token_path, 0o600)


def exchange_code_for_tokens(
    client: dict[str, Any],
    code: str,
    redirect_uri: str,
) -> dict[str, Any]:
    body = urllib.parse.urlencode(
        {
            "code": code,
            "client_id": client["client_id"],
            "client_secret": client["client_secret"],
            "redirect_uri": redirect_uri,
            "grant_type": "authorization_code",
        }
    ).encode("utf-8")
    req = urllib.request.Request(
        client["token_uri"],
        data=body,
        headers={"Content-Type": "application/x-www-form-urlencoded"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            tok = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raise RuntimeError(
            f"OAuth token exchange failed (HTTP {e.code})"
        ) from e
    if not tok.get("refresh_token"):
        raise RuntimeError(
            "Google did not return a refresh_token. "
            "Remove prior app access in Google Account permissions and re-run."
        )
    tok["token_uri"] = client["token_uri"]
    return tok


def verify_connected_channel(access_token: str) -> dict[str, str]:
    req = urllib.request.Request(
        "https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true",
        headers={"Authorization": f"Bearer {access_token}"},
        method="GET",
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        reason = ""
        try:
            err_obj = json.loads(raw).get("error", {})
            errs = err_obj.get("errors") or []
            if errs and isinstance(errs[0], dict):
                reason = str(errs[0].get("reason") or "")
        except Exception:
            reason = ""
        if reason == "youtubeSignupRequired":
            raise RuntimeError(
                "YouTube returned 'youtubeSignupRequired' (HTTP 401): you selected a Google account "
                "without a YouTube channel. Re-run and pick the Ruella (@ruellaapp) Brand Channel."
            ) from e
        suffix = f" (reason: {reason})" if reason else ""
        raise RuntimeError(f"YouTube channel verification failed (HTTP {e.code}){suffix}") from e
    items = data.get("items") or []
    if not items:
        return {"id": "", "title": "(no channel returned)"}
    first = items[0]
    snippet = first.get("snippet") or {}
    return {
        "id": str(first.get("id", "")),
        "title": str(snippet.get("title", "")),
    }


class _ReusableHTTPServer(http.server.HTTPServer):
    allow_reuse_address = True


def run_interactive_auth(
    creds_dir: pathlib.Path,
    *,
    open_browser: bool = True,
    port: int = 0,
    timeout_sec: int = 300,
) -> dict[str, str]:
    client = load_installed_client(creds_dir / "youtube_client_secret.json")
    token_path = creds_dir / "youtube_token.json"
    expected_state = secrets.token_urlsafe(24)
    result: dict[str, str] = {}
    done = threading.Event()

    class CallbackHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:
            return

        def do_GET(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            qs = urllib.parse.parse_qs(parsed.query)
            err = qs.get("error", [None])[0]
            state = qs.get("state", [None])[0]
            code = qs.get("code", [None])[0]
            if err:
                result["error"] = str(err)
                msg = f"Authorization failed: {html.escape(str(err))}. You can close this tab."
                status = 400
            elif state != expected_state or not code:
                result["error"] = "invalid_state_or_missing_code"
                msg = "Invalid OAuth state or missing code. You can close this tab."
                status = 400
            else:
                result["code"] = str(code)
                msg = "Ruella YouTube authorization complete. You can close this tab."
                status = 200
            body = (
                "<!doctype html><html><body style='font-family:Georgia,serif;"
                "background:#FAF8F4;color:#1A1918;padding:48px;text-align:center;'>"
                f"<h2>{msg}</h2></body></html>"
            ).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            done.set()

    server = _ReusableHTTPServer(("127.0.0.1", port), CallbackHandler)
    bound_port = server.server_address[1]
    redirect_uri = f"http://localhost:{bound_port}"
    auth_url = build_auth_url(client, redirect_uri, expected_state)

    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        print("Open this URL in your browser and select the Ruella Brand Channel (@ruellaapp):", flush=True)
        print(auth_url, flush=True)
        if open_browser:
            webbrowser.open(auth_url)
        if not done.wait(timeout=timeout_sec):
            raise SystemExit("Timed out waiting for OAuth callback.")
    finally:
        server.shutdown()
        server.server_close()

    if "error" in result:
        raise SystemExit(f"OAuth authorization error: {result['error']}")

    tokens = exchange_code_for_tokens(client, result["code"], redirect_uri)
    save_token_file(token_path, tokens)
    channel = verify_connected_channel(tokens["access_token"])
    print(f"OK  Saved token to {token_path} (chmod 600)", flush=True)
    print(f"OK  Connected YouTube channel: {channel['title']} ({channel['id']})", flush=True)
    return channel


def main() -> None:
    parser = argparse.ArgumentParser(
        description="One-time local browser OAuth setup for Ruella YouTube Data API v3."
    )
    parser.add_argument("--creds-dir", type=pathlib.Path, default=DEFAULT_CREDS_DIR)
    parser.add_argument("--no-browser", action="store_true")
    parser.add_argument(
        "--port",
        type=int,
        default=0,
        help="Local loopback callback port (0 = ephemeral; use e.g. 8765 for SSH -L forwarding).",
    )
    parser.add_argument("--timeout", type=int, default=300)
    args = parser.parse_args()
    run_interactive_auth(
        args.creds_dir.expanduser(),
        open_browser=not args.no_browser,
        port=args.port,
        timeout_sec=args.timeout,
    )


if __name__ == "__main__":
    main()
