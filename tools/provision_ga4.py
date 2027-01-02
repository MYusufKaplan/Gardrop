#!/usr/bin/env python3
"""Idempotently provision Ruella's GA4 Custom Dimensions and Key Events.

Targets GA4 property 572223972 (project ruella-prod, G-4SRBLBBVQ3).

Token resolution order:
  1. GA4_ACCESS_TOKEN environment variable (pre-minted OAuth bearer token).
  2. Application Default Credentials (ADC) if the token already carries
     https://www.googleapis.com/auth/analytics.edit (unless
     GA4_USE_IMPERSONATION=1). Use your own ruella-prod Desktop OAuth client:
       gcloud auth application-default login \
         --client-id-file=<ruella-prod-desktop-client.json> \
         --scopes=https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/analytics.edit
  3. Service-account impersonation of GA4_SERVICE_ACCOUNT (default:
     ruella-sa@ruella-prod.iam.gserviceaccount.com) via iamcredentials.googleapis.com.

Usage:
  python3 tools/provision_ga4.py
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request

PROJECT_ID = os.environ.get("GCP_PROJECT", "ruella-prod")
PROPERTY_ID = os.environ.get("GA4_PROPERTY_ID", "572223972")
SERVICE_ACCOUNT = os.environ.get(
    "GA4_SERVICE_ACCOUNT", "ruella-sa@ruella-prod.iam.gserviceaccount.com"
)
GA4_SCOPE = "https://www.googleapis.com/auth/analytics.edit"
BASE_URL = f"https://analyticsadmin.googleapis.com/v1beta/properties/{PROPERTY_ID}"

BIND_CMD = (
    f"gcloud iam service-accounts add-iam-policy-binding {SERVICE_ACCOUNT} "
    f"--project={PROJECT_ID} "
    "--member=\"user:<YOUR_GOOGLE_EMAIL>\" "
    "--role=\"roles/iam.serviceAccountTokenCreator\""
)

CUSTOM_DIMENSIONS = [
    # USER scope
    ("USER", "plan", "Plan"),
    ("USER", "app_locale", "App Locale"),
    ("USER", "style_gender", "Style Gender"),
    ("USER", "hijabi_mode", "Hijabi Mode"),
    ("USER", "ai_consent", "AI Consent"),
    ("USER", "wardrobe_bucket", "Wardrobe Size"),
    ("USER", "outfit_bucket", "Outfit Count"),
    ("USER", "auth_provider", "Auth Provider"),
    ("USER", "paper_tone", "Paper Tone"),
    # EVENT scope
    ("EVENT", "trigger_feature", "Paywall Trigger"),
    ("EVENT", "product_id", "Product ID"),
    ("EVENT", "category", "Garment Category"),
    ("EVENT", "is_wishlist", "Is Wishlist"),
    ("EVENT", "room", "Boutique Room"),
    ("EVENT", "target", "Landing CTA Target"),
    ("EVENT", "error_type", "Error Type"),
    ("EVENT", "kind", "Paywall Kind"),
]

KEY_EVENTS = [
    "login",
    "item_added",
    "outfit_created",
    "fit_check_completed",
    "paywall_viewed",
    "begin_checkout",
    "purchase",
]


def _gcloud_bin() -> str:
    return shutil.which("gcloud") or (
        "/opt/homebrew/bin/gcloud"
        if os.path.exists("/opt/homebrew/bin/gcloud")
        else "gcloud"
    )


def _adc_token_with_analytics_scope() -> tuple[str, bool] | None:
    """Return (token, use_quota_header) if ADC already has analytics.edit scope."""
    proc = subprocess.run(
        [_gcloud_bin(), "auth", "application-default", "print-access-token"],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        return None
    token = proc.stdout.strip()
    if not token:
        return None

    data = urllib.parse.urlencode({"access_token": token}).encode("utf-8")
    req = urllib.request.Request(
        "https://oauth2.googleapis.com/tokeninfo",
        data=data,
        method="POST",
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            info = json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, urllib.error.HTTPError, ValueError, OSError):
        return None

    scopes = str(info.get("scope", "")).split()
    if GA4_SCOPE not in scopes:
        return None

    use_quota_header = info.get("azp") == "32555940559.apps.googleusercontent.com"
    return token, use_quota_header


def get_access_token() -> tuple[str, bool]:
    """Return (access_token, use_quota_header)."""
    env_token = os.environ.get("GA4_ACCESS_TOKEN", "").strip()
    if env_token:
        return env_token, True

    if os.environ.get("GA4_USE_IMPERSONATION", "").strip() != "1":
        adc = _adc_token_with_analytics_scope()
        if adc is not None:
            return adc

    proc = subprocess.run(
        [_gcloud_bin(), "auth", "print-access-token"],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0 or not proc.stdout.strip():
        sys.stderr.write(
            "Could not obtain a gcloud user access token.\n"
            "Run `gcloud auth login` or set GA4_ACCESS_TOKEN.\n"
        )
        sys.exit(1)
    user_token = proc.stdout.strip()

    iam_url = (
        f"https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/"
        f"{SERVICE_ACCOUNT}:generateAccessToken"
    )
    payload = json.dumps({"scope": [GA4_SCOPE]}).encode("utf-8")
    req = urllib.request.Request(
        iam_url,
        data=payload,
        method="POST",
        headers={
            "Authorization": f"Bearer {user_token}",
            "x-goog-user-project": PROJECT_ID,
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        body = err.read().decode("utf-8", errors="replace")
        if err.code == 403:
            sys.stderr.write(
                f"Cannot impersonate {SERVICE_ACCOUNT} (HTTP 403).\n"
                f"Grant roles/iam.serviceAccountTokenCreator first:\n  {BIND_CMD}\n"
                f"Details: {body}\n"
            )
            sys.exit(1)
        raise RuntimeError(f"POST {iam_url} -> HTTP {err.code}: {body}") from err

    sa_token = (data.get("accessToken") or "").strip()
    if not sa_token:
        raise RuntimeError(
            f"iamcredentials returned no accessToken for {SERVICE_ACCOUNT}: {data}"
        )
    # Omit x-goog-user-project on analyticsadmin calls: the service account
    # belongs to ruella-prod and does not hold serviceusage.serviceUsageConsumer.
    return sa_token, False


def api_request(
    method: str,
    url: str,
    token: str,
    payload: dict | None = None,
    use_quota_header: bool = False,
) -> dict:
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/json",
    }
    if use_quota_header:
        headers["x-goog-user-project"] = PROJECT_ID
    req = urllib.request.Request(
        url,
        data=data,
        method=method,
        headers=headers,
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as err:
        body = err.read().decode("utf-8", errors="replace")
        if err.code == 403 and "ACCESS_TOKEN_SCOPE_INSUFFICIENT" in body:
            sys.stderr.write(
                "Current token is missing the analytics.edit OAuth scope.\n"
                f"Unset GA4_ACCESS_TOKEN to use impersonation of {SERVICE_ACCOUNT}, "
                "or pass a token with https://www.googleapis.com/auth/analytics.edit.\n"
            )
            sys.exit(2)
        if err.code == 403:
            sys.stderr.write(
                f"GA4 API returned HTTP 403 for property {PROPERTY_ID}.\n"
                f"Option A — Add {SERVICE_ACCOUNT} as an Editor in GA4:\n"
                "  Google Analytics -> Admin -> Property -> Property access management "
                f"(Property {PROPERTY_ID}) -> + -> Add users -> {SERVICE_ACCOUNT} "
                "-> Editor (uncheck Notify new users by email) -> Add\n"
                "Option B — If GA4 rejects adding a service account email, authenticate "
                "with your own ruella-prod Desktop OAuth client:\n"
                "  gcloud auth application-default login "
                "--client-id-file=<ruella-prod-desktop-client.json> "
                "--scopes=https://www.googleapis.com/auth/cloud-platform,"
                f"{GA4_SCOPE}\n"
                f"Details: {body}\n"
            )
            sys.exit(3)
        raise RuntimeError(f"{method} {url} -> HTTP {err.code}: {body}") from err


def main() -> int:
    token, use_quota_header = get_access_token()

    existing_dims_resp = api_request(
        "GET",
        f"{BASE_URL}/customDimensions?pageSize=200",
        token,
        use_quota_header=use_quota_header,
    )
    existing_dims = {
        (d.get("scope"), d.get("parameterName"))
        for d in existing_dims_resp.get("customDimensions", [])
    }

    created_dims = 0
    for scope, param, display_name in CUSTOM_DIMENSIONS:
        if (scope, param) in existing_dims:
            print(f"[skip] dimension {scope}:{param}")
            continue
        api_request(
            "POST",
            f"{BASE_URL}/customDimensions",
            token,
            {
                "scope": scope,
                "parameterName": param,
                "displayName": display_name,
                "disallowAdsPersonalization": True,
            },
            use_quota_header=use_quota_header,
        )
        created_dims += 1
        print(f"[created] dimension {scope}:{param} ({display_name})")

    existing_keys_resp = api_request(
        "GET",
        f"{BASE_URL}/keyEvents?pageSize=200",
        token,
        use_quota_header=use_quota_header,
    )
    existing_keys = {
        k.get("eventName") for k in existing_keys_resp.get("keyEvents", [])
    }

    created_keys = 0
    for event_name in KEY_EVENTS:
        if event_name in existing_keys:
            print(f"[skip] keyEvent {event_name}")
            continue
        api_request(
            "POST",
            f"{BASE_URL}/keyEvents",
            token,
            {
                "eventName": event_name,
                "countingMethod": "ONCE_PER_EVENT",
            },
            use_quota_header=use_quota_header,
        )
        created_keys += 1
        print(f"[created] keyEvent {event_name}")

    print(
        f"Done for property {PROPERTY_ID}: "
        f"{created_dims} dimension(s) created, {created_keys} key event(s) created."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
