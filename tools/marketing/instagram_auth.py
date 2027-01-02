#!/usr/bin/env python3
"""Interactive Facebook Login for Business OAuth helper for Ruella Instagram.

Reads app_id, app_secret, and config_id from:
    ~/.config/ruella/social/instagram.json

Re-authorizes the Business Integration System User token (with updated scopes
such as instagram_manage_insights), atomically updates ONLY access_token in
instagram.json (chmod 600), and verifies granted scopes via debug_token.

Never prints secrets, authorization codes, or access tokens.

Usage (remote Mac browser via Tailscale SSH port-forward):
    ssh -L 8766:127.0.0.1:8766 myusuf@100.95.75.101 \\
      "python3 /home/myusuf/Projects/Gardrop/tools/marketing/instagram_auth.py --no-browser --port 8766"

Usage (manual redirect URI / paste callback URL):
    python3 tools/marketing/instagram_auth.py --no-browser --manual --redirect-uri https://ruella.app/callback
"""
from __future__ import annotations

import argparse
import html
import http.server
import json
import os
import pathlib
import re
import secrets
import threading
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from typing import Any

DEFAULT_CREDS_DIR = pathlib.Path.home() / ".config" / "ruella" / "social"
OAUTH_DIALOG_URL = "https://www.facebook.com/v22.0/dialog/oauth"
GRAPH_API_BASE = "https://graph.facebook.com/v22.0"

_SECRET_QS_RE = re.compile(r"((?:access_token|client_secret|code)=)[^&\s]+", re.IGNORECASE)


def _redact(text: str) -> str:
    return _SECRET_QS_RE.sub(r"\1[REDACTED]", text)


class _ReusableHTTPServer(http.server.HTTPServer):
    allow_reuse_address = True


def load_instagram_config(ig_path: pathlib.Path) -> dict[str, Any]:
    if not ig_path.exists():
        raise SystemExit(f"Instagram credentials file not found: {ig_path}")
    data = json.loads(ig_path.read_text(encoding="utf-8"))
    for key in ("app_id", "app_secret", "config_id"):
        if not data.get(key):
            raise SystemExit(f"Missing '{key}' in {ig_path}")
    return data


def build_auth_url(
    cfg: dict[str, Any],
    redirect_uri: str,
    state: str,
) -> str:
    params = {
        "client_id": str(cfg["app_id"]),
        "config_id": str(cfg["config_id"]),
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "override_default_response_type": "true",
        "auth_type": "rerequest",
        "state": state,
    }
    return f"{OAUTH_DIALOG_URL}?{urllib.parse.urlencode(params)}"


def extract_code_from_input(raw: str, expected_state: str | None = None) -> str:
    """Extract OAuth code from a full callback URL or a bare code string."""
    val = raw.strip()
    if not val:
        raise RuntimeError("Empty callback input.")
    if val.startswith(("http://", "https://")):
        qs = urllib.parse.parse_qs(urllib.parse.urlparse(val).query)
        if qs.get("error"):
            raise RuntimeError(f"OAuth authorization error: {qs['error'][0]}")
        if expected_state is not None and qs.get("state", [None])[0] != expected_state:
            raise RuntimeError("OAuth state mismatch.")
        code = qs.get("code", [""])[0]
        if not code:
            raise RuntimeError("No 'code' parameter found in callback URL.")
        return code
    return val


def exchange_code_for_token(
    cfg: dict[str, Any],
    code: str,
    redirect_uri: str,
) -> str:
    params = urllib.parse.urlencode(
        {
            "client_id": str(cfg["app_id"]),
            "client_secret": str(cfg["app_secret"]),
            "redirect_uri": redirect_uri,
            "code": code,
        }
    )
    url = f"{GRAPH_API_BASE}/oauth/access_token?{params}"
    try:
        with urllib.request.urlopen(url, timeout=30) as resp:
            tok = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        body = _redact(e.read().decode("utf-8", errors="replace"))
        raise RuntimeError(f"Meta token exchange failed (HTTP {e.code}): {body[:400]}") from e
    access_token = str(tok.get("access_token", "")).strip()
    if not access_token:
        raise RuntimeError("Meta did not return an access_token.")
    return access_token


def save_instagram_token(ig_path: pathlib.Path, access_token: str) -> None:
    """Atomically replace access_token while preserving app_id/app_secret/config_id and chmod 600."""
    ig_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(ig_path.parent, 0o700)
    except OSError:
        pass
    existing = json.loads(ig_path.read_text(encoding="utf-8")) if ig_path.exists() else {}
    existing["access_token"] = access_token
    tmp = ig_path.with_suffix(".json.tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(existing, fh, indent=2)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise
    os.replace(tmp, ig_path)
    os.chmod(ig_path, 0o600)


def inspect_token_metadata(cfg: dict[str, Any], access_token: str) -> dict[str, Any]:
    app_token = f"{cfg['app_id']}|{cfg['app_secret']}"
    params = urllib.parse.urlencode(
        {
            "input_token": access_token,
            "access_token": app_token,
        }
    )
    url = f"{GRAPH_API_BASE}/debug_token?{params}"
    try:
        with urllib.request.urlopen(url, timeout=20) as resp:
            data = json.loads(resp.read().decode("utf-8")).get("data", {})
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"debug_token check failed (HTTP {e.code})") from e
    scopes = list(data.get("scopes") or [])
    return {
        "type": str(data.get("type", "")),
        "is_valid": bool(data.get("is_valid")),
        "expires_at": int(data.get("expires_at", -1)),
        "scopes": scopes,
        "has_insights": "instagram_manage_insights" in scopes,
    }


def run_interactive_auth(
    creds_dir: pathlib.Path,
    *,
    open_browser: bool = True,
    port: int = 8766,
    callback_path: str = "/callback",
    redirect_uri_override: str | None = None,
    manual: bool = False,
    timeout_sec: int = 300,
) -> dict[str, Any]:
    ig_path = creds_dir / "instagram.json"
    cfg = load_instagram_config(ig_path)
    expected_state = secrets.token_urlsafe(24)

    if manual:
        redirect_uri = redirect_uri_override or f"http://localhost:{port}{callback_path}"
        auth_url = build_auth_url(cfg, redirect_uri, expected_state)
        print("Open this URL in your browser, approve @ruellaapp (including Insights):", flush=True)
        print(auth_url, flush=True)
        if open_browser:
            webbrowser.open(auth_url)
        raw = input("\nPaste the full redirected URL (or authorization code): ")
        code = extract_code_from_input(raw, expected_state=expected_state)
    else:
        result: dict[str, str] = {}
        done = threading.Event()
        norm_path = callback_path if callback_path.startswith("/") else f"/{callback_path}"

        class CallbackHandler(http.server.BaseHTTPRequestHandler):
            def log_message(self, format: str, *args: Any) -> None:
                return

            def do_GET(self) -> None:  # noqa: N802
                parsed = urllib.parse.urlparse(self.path)
                if parsed.path != norm_path:
                    self.send_response(404)
                    self.end_headers()
                    return
                qs = urllib.parse.parse_qs(parsed.query)
                err = qs.get("error", [None])[0]
                state = qs.get("state", [None])[0]
                code_val = qs.get("code", [None])[0]
                if err:
                    result["error"] = str(err)
                    msg = f"Authorization failed: {html.escape(str(err))}. You can close this tab."
                    status = 400
                elif state != expected_state or not code_val:
                    result["error"] = "invalid_state_or_missing_code"
                    msg = "Invalid OAuth state or missing code. You can close this tab."
                    status = 400
                else:
                    result["code"] = str(code_val)
                    msg = "Ruella Instagram authorization complete. You can close this tab."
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
        redirect_uri = redirect_uri_override or f"http://localhost:{bound_port}{norm_path}"
        auth_url = build_auth_url(cfg, redirect_uri, expected_state)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            print("Open this URL in your browser and approve @ruellaapp (including Insights):", flush=True)
            print(auth_url, flush=True)
            print(f"\nListening for callback on http://127.0.0.1:{bound_port}{norm_path}", flush=True)
            print("If Meta reports redirect_uri mismatch, add that URI in Valid OAuth Redirect URIs or re-run with --manual --redirect-uri <uri>.", flush=True)
            if open_browser:
                webbrowser.open(auth_url)
            if not done.wait(timeout=timeout_sec):
                raise SystemExit("Timed out waiting for OAuth callback.")
        finally:
            server.shutdown()
            server.server_close()
        if "error" in result:
            raise SystemExit(f"OAuth authorization error: {result['error']}")
        code = result["code"]

    access_token = exchange_code_for_token(cfg, code, redirect_uri)
    save_instagram_token(ig_path, access_token)
    meta = inspect_token_metadata(cfg, access_token)
    print(f"OK  Updated access_token in {ig_path} (chmod 600)", flush=True)
    print(f"OK  Token type={meta['type']} valid={meta['is_valid']} expires_at={meta['expires_at']}", flush=True)
    print(f"OK  Scopes: {meta['scopes']}", flush=True)
    print(f"OK  instagram_manage_insights granted: {meta['has_insights']}", flush=True)
    return meta


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Interactive Facebook Login for Business OAuth helper for Ruella Instagram."
    )
    parser.add_argument("--creds-dir", type=pathlib.Path, default=DEFAULT_CREDS_DIR)
    parser.add_argument("--no-browser", action="store_true")
    parser.add_argument("--port", type=int, default=8766)
    parser.add_argument("--callback-path", default="/callback")
    parser.add_argument("--redirect-uri", default=None)
    parser.add_argument("--manual", action="store_true", help="Prompt to paste callback URL or code instead of local HTTP listener.")
    parser.add_argument("--timeout", type=int, default=300)
    args = parser.parse_args()
    run_interactive_auth(
        args.creds_dir.expanduser(),
        open_browser=not args.no_browser,
        port=args.port,
        callback_path=args.callback_path,
        redirect_uri_override=args.redirect_uri,
        manual=args.manual,
        timeout_sec=args.timeout,
    )


if __name__ == "__main__":
    main()
