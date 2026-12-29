#!/usr/bin/env python3
"""Idempotent store & RevenueCat provisioning tool for Ruella (app.ruella.mobile).

Reads credentials ONLY from outside the repo:
  - ~/.appstoreconnect/AuthKey_66Z864RBJ7.p8
  - ~/.appstoreconnect/SubscriptionKey_9GA6HJJS27.p8
  - ~/.config/ruella/play-publisher-key.json
  - ~/.config/ruella/revenuecat-v2.key
  - ~/.config/ruella/revenuecat-webhook.secret (auto-generated if missing)

Never prints secret material. Safe to re-run repeatedly.

Usage:
  python3 tools/provision_stores.py [--only asc|play|rc|all] [--dry-run]
"""

from __future__ import annotations

import argparse
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path
from typing import Any

import jwt

# Non-secret identifiers
PACKAGE_NAME = "app.ruella.mobile"
BUNDLE_ID = "app.ruella.mobile"
ASC_APP_ID = "6853576351"
ASC_ISSUER_ID = "7b7cefed-56e0-4e63-b069-c89ea49b2407"
ASC_KEY_ID = "66Z864RBJ7"
APPLE_TEAM_ID = "5544F3J493"
RC_PROJECT_ID = "proj34088218"
RC_ENTITLEMENT_ID = "entl2291dd5cbb"  # ruella_plus
RC_OFFERING_ID = "ofrngc71977bf99"  # default (is_current: true)
WEBHOOK_URL = "https://ruella-api-lcja37oraa-ew.a.run.app/api/webhooks/revenuecat"

HOME = Path.home()
ASC_KEY_PATH = HOME / ".appstoreconnect" / f"AuthKey_{ASC_KEY_ID}.p8"
PLAY_KEY_PATH = HOME / ".config" / "ruella" / "play-publisher-key.json"
RC_KEY_PATH = HOME / ".config" / "ruella" / "revenuecat-v2.key"
RC_WEBHOOK_SECRET_PATH = HOME / ".config" / "ruella" / "revenuecat-webhook.secret"

SUB_GROUP_REF_NAME = "Ruella Plus"

SUBSCRIPTIONS = [
    {
        "product_id": "ruella_plus_monthly",
        "base_plan_id": "monthly",
        "asc_period": "ONE_MONTH",
        "play_period": "P1M",
        "ref_name": "Ruella Plus Monthly",
        "usd": "5.99",
        "try": "179.99",
        "rc_pkg_key": "$rc_monthly",
        "rc_pkg_display": "Monthly",
        "rc_position": 0,
        "rc_display_name": "Ruella Plus (Monthly)",
        "localizations": {
            "en-US": {
                "title": "Ruella Plus (Monthly)",
                "asc_desc": "30 monthly Credits, Bulk Upload and AI wardrobe tools.",
                "play_desc": "30 monthly Credits, Bulk Upload, Style DNA, and full wardrobe AI tools.",
                "benefits": [
                    "30 Credits every month (+10 rollover)",
                    "Bulk Upload for fast closet setup",
                    "Style DNA & Wardrobe Gap analysis",
                ],
            },
            "tr": {
                "play_locale": "tr-TR",
                "title": "Ruella Plus (Aylık)",
                "asc_desc": "Ayda 30 Kredi, Toplu Ekleme ve Stil DNA'sı.",
                "play_desc": "Ayda 30 Kredi, Toplu Ekleme ve Stil DNA'sı ile dolabını zahmetsizce yönet.",
                "benefits": [
                    "Ayda 30 Kredi (+10 devir hakkı)",
                    "Toplu Fotoğraf Ekleme",
                    "Stil DNA'sı ve Dolap Boşlukları",
                ],
            },
        },
    },
    {
        "product_id": "ruella_plus_annual",
        "base_plan_id": "annual",
        "asc_period": "ONE_YEAR",
        "play_period": "P1Y",
        "ref_name": "Ruella Plus Annual",
        "usd": "49.99",
        "try": "1599.99",
        "rc_pkg_key": "$rc_annual",
        "rc_pkg_display": "Yearly",
        "rc_position": 1,
        "rc_display_name": "Ruella Plus (Annual)",
        "localizations": {
            "en-US": {
                "title": "Ruella Plus (Annual)",
                "asc_desc": "30 monthly Credits & full AI tools at annual savings.",
                "play_desc": "30 monthly Credits, Bulk Upload, and full wardrobe AI tools at annual savings.",
                "benefits": [
                    "30 Credits every month (360/year)",
                    "Bulk Upload & Batch Mannequins",
                    "All Style DNA & Wardrobe AI tools",
                ],
            },
            "tr": {
                "play_locale": "tr-TR",
                "title": "Ruella Plus (Yıllık)",
                "asc_desc": "Ayda 30 Kredi ve tüm AI araçları yıllık avantajla.",
                "play_desc": "Ayda 30 Kredi, Toplu Ekleme ve tüm AI stil araçları yıllık avantajla.",
                "benefits": [
                    "Ayda 30 Kredi (yıllık 360 Kredi)",
                    "Toplu Ekleme ve Toplu Manken",
                    "Tüm Stil DNA'sı ve AI analiz araçları",
                ],
            },
        },
    },
]

CONSUMABLES = [
    {
        "product_id": "ruella_credits_20",
        "ref_name": "20 Credits",
        "usd": "2.99",
        "try": "99.99",
        "rc_pkg_key": "credits_20",
        "rc_pkg_display": "20 Kredi",
        "rc_position": 2,
        "rc_display_name": "20 Credits Pack",
        "localizations": {
            "en-US": {
                "title": "20 Credits",
                "asc_desc": "20 Credits for Studio Touch-Ups or Mannequins.",
                "play_desc": "20 non-expiring Credits for Studio Touch-Ups or Mannequin Lookbooks.",
            },
            "tr": {
                "play_locale": "tr-TR",
                "title": "20 Kredi",
                "asc_desc": "Süresiz 20 Kredi: Stüdyo veya Manken için.",
                "play_desc": "Süresiz 20 Kredi: 20 Stüdyo çekimi veya 10 Manken kombini için.",
            },
        },
    },
    {
        "product_id": "ruella_credits_60",
        "ref_name": "60 Credits",
        "usd": "6.99",
        "try": "269.99",
        "rc_pkg_key": "credits_60",
        "rc_pkg_display": "60 Kredi",
        "rc_position": 3,
        "rc_display_name": "60 Credits Pack",
        "localizations": {
            "en-US": {
                "title": "60 Credits",
                "asc_desc": "60 Credits for Studio Touch-Ups or Mannequins.",
                "play_desc": "60 non-expiring Credits for Studio Touch-Ups or Mannequin Lookbooks.",
            },
            "tr": {
                "play_locale": "tr-TR",
                "title": "60 Kredi",
                "asc_desc": "Süresiz 60 Kredi: Stüdyo veya Manken için.",
                "play_desc": "Süresiz 60 Kredi: 60 Stüdyo çekimi veya 30 Manken kombini için.",
            },
        },
    },
    {
        "product_id": "ruella_credits_150",
        "ref_name": "150 Credits",
        "usd": "14.99",
        "try": "599.99",
        "rc_pkg_key": "credits_150",
        "rc_pkg_display": "150 Kredi",
        "rc_position": 4,
        "rc_display_name": "150 Credits Pack",
        "localizations": {
            "en-US": {
                "title": "150 Credits",
                "asc_desc": "150 Credits to digitize your wardrobe in studio style.",
                "play_desc": "150 non-expiring Credits to digitize your entire wardrobe in studio quality.",
            },
            "tr": {
                "play_locale": "tr-TR",
                "title": "150 Kredi",
                "asc_desc": "Süresiz 150 Kredi: Tüm dolabını dijitalleştir.",
                "play_desc": "Süresiz 150 Kredi: Tüm dolabını stüdyo kalitesinde dijitalleştir.",
            },
        },
    },
]


class HttpError(RuntimeError):
    def __init__(self, status: int, body: str, url: str):
        super().__init__(f"HTTP {status} for {url}: {body}")
        self.status = status
        self.body = body
        self.url = url


def http_json(
    method: str,
    url: str,
    headers: dict[str, str],
    payload: Any = None,
    retries: int = 4,
) -> tuple[int, Any]:
    data = None
    req_headers = dict(headers)
    req_headers.setdefault("Accept", "application/json")
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        req_headers["Content-Type"] = "application/json"

    for attempt in range(retries + 1):
        req = urllib.request.Request(url, data=data, headers=req_headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                raw = resp.read().decode("utf-8", errors="replace").strip()
                if not raw:
                    return resp.status, {}
                return resp.status, json.loads(raw)
        except urllib.error.HTTPError as e:
            raw = e.read().decode("utf-8", errors="replace")
            if e.code in (429, 500, 502, 503, 504) and attempt < retries:
                wait = min(16.0, (2 ** attempt) * 1.2)
                print(f"    [retry {attempt + 1}] HTTP {e.code} on {url}, sleeping {wait:.1f}s")
                time.sleep(wait)
                continue
            raise HttpError(e.code, raw, url) from None
    raise RuntimeError(f"Unreachable retry loop for {url}")


def dec_to_play_money(amount: str, currency: str) -> dict[str, Any]:
    d = Decimal(amount).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    units = int(d)
    nanos = int((d - Decimal(units)) * Decimal("1000000000"))
    return {"currencyCode": currency, "units": str(units), "nanos": nanos}


def pick_closest_price_point(points: list[dict[str, Any]], target_str: str) -> dict[str, Any]:
    target = Decimal(target_str)
    exact = [p for p in points if Decimal(p["attributes"]["customerPrice"]) == target]
    if exact:
        return exact[0]
    return min(points, key=lambda p: abs(Decimal(p["attributes"]["customerPrice"]) - target))


def ensure_webhook_secret() -> str:
    if RC_WEBHOOK_SECRET_PATH.exists():
        val = RC_WEBHOOK_SECRET_PATH.read_text(encoding="utf-8").strip()
        if val:
            os.chmod(RC_WEBHOOK_SECRET_PATH, 0o600)
            return val
    RC_WEBHOOK_SECRET_PATH.parent.mkdir(parents=True, exist_ok=True)
    secret = secrets.token_hex(32)
    fd = os.open(RC_WEBHOOK_SECRET_PATH, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(secret)
    os.chmod(RC_WEBHOOK_SECRET_PATH, 0o600)
    return secret


# ==============================================================================
# APP STORE CONNECT
# ==============================================================================


class AscClient:
    BASE = "https://api.appstoreconnect.apple.com"

    def __init__(self, dry_run: bool = False):
        self.dry_run = dry_run
        self._key = ASC_KEY_PATH.read_text(encoding="utf-8")
        self._tok = ""
        self._exp = 0

    def _headers(self) -> dict[str, str]:
        now = int(time.time())
        if now >= self._exp - 60:
            self._exp = now + 900
            self._tok = jwt.encode(
                {"iss": ASC_ISSUER_ID, "iat": now, "exp": self._exp, "aud": "appstoreconnect-v1"},
                self._key,
                algorithm="ES256",
                headers={"kid": ASC_KEY_ID, "typ": "JWT"},
            )
        return {"Authorization": f"Bearer {self._tok}"}

    def get(self, path_or_url: str) -> dict[str, Any]:
        url = path_or_url if path_or_url.startswith("http") else self.BASE + path_or_url
        _, body = http_json("GET", url, self._headers())
        return body

    def get_all(self, path: str) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
        items: list[dict[str, Any]] = []
        included: list[dict[str, Any]] = []
        next_url: str | None = self.BASE + path
        while next_url:
            body = self.get(next_url)
            items.extend(body.get("data", []))
            included.extend(body.get("included", []))
            next_url = body.get("links", {}).get("next")
        return items, included

    def post(self, path: str, payload: dict[str, Any]) -> dict[str, Any]:
        if self.dry_run:
            print(f"    [DRY-RUN ASC POST] {path}")
            return {"data": {"id": "dry-run-id"}}
        _, body = http_json("POST", self.BASE + path, self._headers(), payload)
        return body

    def patch(self, path: str, payload: dict[str, Any]) -> dict[str, Any]:
        if self.dry_run:
            print(f"    [DRY-RUN ASC PATCH] {path}")
            return {"data": {"id": "dry-run-id"}}
        _, body = http_json("PATCH", self.BASE + path, self._headers(), payload)
        return body


def provision_asc(dry_run: bool) -> dict[str, Any]:
    print("\n=== APP STORE CONNECT ===")
    asc = AscClient(dry_run=dry_run)
    summary: dict[str, Any] = {
        "app_id": ASC_APP_ID,
        "subscription_group_id": None,
        "subscriptions": {},
        "consumables": {},
    }

    territories, _ = asc.get_all("/v1/territories?limit=200")
    all_territory_ids = [t["id"] for t in territories]
    print(f"  Loaded {len(all_territory_ids)} App Store territories")

    # 1. Subscription Group
    groups, _ = asc.get_all(f"/v1/apps/{ASC_APP_ID}/subscriptionGroups?limit=200")
    group = next((g for g in groups if g["attributes"]["referenceName"] == SUB_GROUP_REF_NAME), None)
    if not group:
        print(f"  Creating subscription group '{SUB_GROUP_REF_NAME}'...")
        res = asc.post(
            "/v1/subscriptionGroups",
            {
                "data": {
                    "type": "subscriptionGroups",
                    "attributes": {"referenceName": SUB_GROUP_REF_NAME},
                    "relationships": {"app": {"data": {"type": "apps", "id": ASC_APP_ID}}},
                }
            },
        )
        group = res["data"]
    else:
        print(f"  Found subscription group '{SUB_GROUP_REF_NAME}' ({group['id']})")
    group_id = group["id"]
    summary["subscription_group_id"] = group_id

    if not dry_run:
        glocs, _ = asc.get_all(f"/v1/subscriptionGroups/{group_id}/subscriptionGroupLocalizations?limit=50")
        existing_gloc_locales = {l["attributes"]["locale"] for l in glocs}
        for locale in ("en-US", "tr"):
            if locale not in existing_gloc_locales:
                print(f"  Creating subscription group localization ({locale})...")
                asc.post(
                    "/v1/subscriptionGroupLocalizations",
                    {
                        "data": {
                            "type": "subscriptionGroupLocalizations",
                            "attributes": {
                                "locale": locale,
                                "name": SUB_GROUP_REF_NAME,
                                "customAppName": "Ruella",
                            },
                            "relationships": {
                                "subscriptionGroup": {
                                    "data": {"type": "subscriptionGroups", "id": group_id}
                                }
                            },
                        }
                    },
                )

    # 2. Subscriptions
    existing_subs, _ = ([], []) if dry_run and group_id == "dry-run-id" else asc.get_all(
        f"/v1/subscriptionGroups/{group_id}/subscriptions?limit=200"
    )
    subs_by_pid = {s["attributes"]["productId"]: s for s in existing_subs}

    for spec in SUBSCRIPTIONS:
        pid = spec["product_id"]
        print(f"\n  [ASC Sub] {pid}")
        sub = subs_by_pid.get(pid)
        if not sub:
            res = asc.post(
                "/v1/subscriptions",
                {
                    "data": {
                        "type": "subscriptions",
                        "attributes": {
                            "name": spec["ref_name"],
                            "productId": pid,
                            "subscriptionPeriod": spec["asc_period"],
                            "groupLevel": 1,
                            "familySharable": False,
                            "reviewNote": "Ruella Plus unlocks 30 monthly AI Credits, Bulk Upload, and wardrobe AI tools. No free trial.",
                        },
                        "relationships": {
                            "group": {"data": {"type": "subscriptionGroups", "id": group_id}}
                        },
                    }
                },
            )
            sub = res["data"]
            print(f"    Created subscription id={sub['id']}")
        else:
            print(f"    Existing subscription id={sub['id']}")
        sub_id = sub["id"]

        if dry_run:
            summary["subscriptions"][pid] = {"id": sub_id, "dry_run": True}
            continue

        # Localizations
        slocs, _ = asc.get_all(f"/v1/subscriptions/{sub_id}/subscriptionLocalizations?limit=50")
        existing_locales = {l["attributes"]["locale"] for l in slocs}
        for locale, lmeta in spec["localizations"].items():
            if locale not in existing_locales:
                print(f"    Adding localization {locale}...")
                asc.post(
                    "/v1/subscriptionLocalizations",
                    {
                        "data": {
                            "type": "subscriptionLocalizations",
                            "attributes": {
                                "locale": locale,
                                "name": lmeta["title"],
                                "description": lmeta["asc_desc"],
                            },
                            "relationships": {
                                "subscription": {"data": {"type": "subscriptions", "id": sub_id}}
                            },
                        }
                    },
                )

        # Availability (all territories)
        try:
            asc.get(f"/v1/subscriptions/{sub_id}/subscriptionAvailability")
            print("    Availability already configured")
        except HttpError as e:
            if e.status == 404:
                print(f"    Setting availability ({len(all_territory_ids)} territories)...")
                asc.post(
                    "/v1/subscriptionAvailabilities",
                    {
                        "data": {
                            "type": "subscriptionAvailabilities",
                            "attributes": {"availableInNewTerritories": True},
                            "relationships": {
                                "subscription": {"data": {"type": "subscriptions", "id": sub_id}},
                                "availableTerritories": {
                                    "data": [{"type": "territories", "id": tid} for tid in all_territory_ids]
                                },
                            },
                        }
                    },
                )
            else:
                raise

        # Price points
        usa_pts, _ = asc.get_all(f"/v1/subscriptions/{sub_id}/pricePoints?filter[territory]=USA&limit=200")
        tur_pts, _ = asc.get_all(f"/v1/subscriptions/{sub_id}/pricePoints?filter[territory]=TUR&limit=200")
        usa_pt = pick_closest_price_point(usa_pts, spec["usd"])
        tur_pt = pick_closest_price_point(tur_pts, spec["try"])
        usa_actual = usa_pt["attributes"]["customerPrice"]
        tur_actual = tur_pt["attributes"]["customerPrice"]
        print(f"    Selected ASC price points: USA=${usa_actual} ({usa_pt['id']}), TUR=₺{tur_actual} ({tur_pt['id']})")

        # Existing prices
        cur_prices, cur_inc = asc.get_all(
            f"/v1/subscriptions/{sub_id}/prices?include=territory,subscriptionPricePoint&limit=200"
        )
        existing_price_territories: dict[str, str] = {}
        for pr in cur_prices:
            t_rel = pr.get("relationships", {}).get("territory", {}).get("data", {})
            pp_rel = pr.get("relationships", {}).get("subscriptionPricePoint", {}).get("data", {})
            if t_rel.get("id"):
                existing_price_territories[t_rel["id"]] = pp_rel.get("id", "")

        # Check if USA & TUR already match desired price points and coverage is complete
        if (
            len(existing_price_territories) >= len(all_territory_ids) - 2
            and existing_price_territories.get("USA") == usa_pt["id"]
            and existing_price_territories.get("TUR") == tur_pt["id"]
        ):
            print(f"    All {len(existing_price_territories)} territory prices already set (USA=${usa_actual}, TUR=₺{tur_actual})")
        else:
            eq_pts, eq_inc = asc.get_all(
                f"/v1/subscriptionPricePoints/{usa_pt['id']}/equalizations?include=territory&limit=200"
            )
            desired_by_territory: dict[str, str] = {"USA": usa_pt["id"], "TUR": tur_pt["id"]}
            for ep in eq_pts:
                tid = ep.get("relationships", {}).get("territory", {}).get("data", {}).get("id")
                if tid and tid not in ("USA", "TUR"):
                    desired_by_territory[tid] = ep["id"]

            to_set = [
                (tid, ppid)
                for tid, ppid in sorted(desired_by_territory.items())
                if existing_price_territories.get(tid) != ppid
            ]
            print(f"    Applying {len(to_set)} subscription territory prices (USA=${usa_actual}, TUR=₺{tur_actual})...")

            # Apply in parallel via small PATCH first; if Apple rejects PATCH prices, use POST per territory.
            applied_ok = False
            if len(to_set) > 5:
                try:
                    data_refs = []
                    included_objs = []
                    for i, (tid, ppid) in enumerate(to_set):
                        tmp_id = f"${{price_{i}}}"
                        data_refs.append({"type": "subscriptionPrices", "id": tmp_id})
                        included_objs.append(
                            {
                                "type": "subscriptionPrices",
                                "id": tmp_id,
                                "attributes": {"startDate": None, "preserveCurrentPrice": False},
                                "relationships": {
                                    "subscriptionPricePoint": {
                                        "data": {"type": "subscriptionPricePoints", "id": ppid}
                                    }
                                },
                            }
                        )
                    asc.patch(
                        f"/v1/subscriptions/{sub_id}",
                        {
                            "data": {
                                "type": "subscriptions",
                                "id": sub_id,
                                "relationships": {"prices": {"data": data_refs}},
                            },
                            "included": included_objs,
                        },
                    )
                    applied_ok = True
                    print(f"    Bulk PATCH applied {len(to_set)} territory prices!")
                except HttpError as e:
                    print(f"    Bulk PATCH not accepted (HTTP {e.status}); falling back to POST /v1/subscriptionPrices")

            if not applied_ok:
                # Always set USA and TUR first so critical markets succeed immediately
                to_set.sort(key=lambda item: (0 if item[0] == "USA" else 1 if item[0] == "TUR" else 2, item[0]))
                done = 0
                for tid, ppid in to_set:
                    try:
                        asc.post(
                            "/v1/subscriptionPrices",
                            {
                                "data": {
                                    "type": "subscriptionPrices",
                                    "attributes": {"startDate": None, "preserveCurrentPrice": False},
                                    "relationships": {
                                        "subscription": {"data": {"type": "subscriptions", "id": sub_id}},
                                        "subscriptionPricePoint": {
                                            "data": {"type": "subscriptionPricePoints", "id": ppid}
                                        },
                                    },
                                }
                            },
                        )
                        done += 1
                    except HttpError as e:
                        # 409 can occur if price already exists for territory
                        if e.status == 409 and "already" in e.body.lower():
                            done += 1
                            continue
                        raise
                    if done % 25 == 0 or done == len(to_set):
                        print(f"      progress: {done}/{len(to_set)}")

        summary["subscriptions"][pid] = {
            "id": sub_id,
            "usa_price": f"${usa_actual}",
            "tur_price": f"₺{tur_actual}",
            "tur_target": f"₺{spec['try']}",
        }

    # 3. Consumable IAPs (v2)
    existing_iaps, _ = asc.get_all(f"/v1/apps/{ASC_APP_ID}/inAppPurchasesV2?limit=200")
    iaps_by_pid = {i["attributes"]["productId"]: i for i in existing_iaps}

    for spec in CONSUMABLES:
        pid = spec["product_id"]
        print(f"\n  [ASC Consumable] {pid}")
        iap = iaps_by_pid.get(pid)
        if not iap:
            res = asc.post(
                "/v2/inAppPurchases",
                {
                    "data": {
                        "type": "inAppPurchases",
                        "attributes": {
                            "name": spec["ref_name"],
                            "productId": pid,
                            "inAppPurchaseType": "CONSUMABLE",
                            "familySharable": False,
                            "reviewNote": "Non-expiring Ruella AI Credits used for Studio Touch-Ups (1 Credit) and Mannequin Lookbooks (2 Credits).",
                        },
                        "relationships": {"app": {"data": {"type": "apps", "id": ASC_APP_ID}}},
                    }
                },
            )
            iap = res["data"]
            print(f"    Created consumable id={iap['id']}")
        else:
            print(f"    Existing consumable id={iap['id']}")
        iap_id = iap["id"]

        if dry_run:
            summary["consumables"][pid] = {"id": iap_id, "dry_run": True}
            continue

        # Localizations
        ilocs, _ = asc.get_all(f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations?limit=50")
        existing_locales = {l["attributes"]["locale"] for l in ilocs}
        for locale, lmeta in spec["localizations"].items():
            if locale not in existing_locales:
                print(f"    Adding localization {locale}...")
                asc.post(
                    "/v1/inAppPurchaseLocalizations",
                    {
                        "data": {
                            "type": "inAppPurchaseLocalizations",
                            "attributes": {
                                "locale": locale,
                                "name": lmeta["title"],
                                "description": lmeta["asc_desc"],
                            },
                            "relationships": {
                                "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}}
                            },
                        }
                    },
                )

        # Availability
        try:
            asc.get(f"/v2/inAppPurchases/{iap_id}/inAppPurchaseAvailability")
            print("    Availability already configured")
        except HttpError as e:
            if e.status == 404:
                print(f"    Setting availability ({len(all_territory_ids)} territories)...")
                asc.post(
                    "/v1/inAppPurchaseAvailabilities",
                    {
                        "data": {
                            "type": "inAppPurchaseAvailabilities",
                            "attributes": {"availableInNewTerritories": True},
                            "relationships": {
                                "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                                "availableTerritories": {
                                    "data": [{"type": "territories", "id": tid} for tid in all_territory_ids]
                                },
                            },
                        }
                    },
                )
            else:
                raise

        # Price points
        usa_pts, _ = asc.get_all(f"/v2/inAppPurchases/{iap_id}/pricePoints?filter[territory]=USA&limit=200")
        tur_pts, _ = asc.get_all(f"/v2/inAppPurchases/{iap_id}/pricePoints?filter[territory]=TUR&limit=200")
        usa_pt = pick_closest_price_point(usa_pts, spec["usd"])
        tur_pt = pick_closest_price_point(tur_pts, spec["try"])
        usa_actual = usa_pt["attributes"]["customerPrice"]
        tur_actual = tur_pt["attributes"]["customerPrice"]
        print(f"    Selected ASC price points: USA=${usa_actual} ({usa_pt['id']}), TUR=₺{tur_actual} ({tur_pt['id']})")

        # Apply price schedule (idempotent check first)
        needs_schedule = True
        try:
            mp, _ = asc.get_all(
                f"/v1/inAppPurchasePriceSchedules/{iap_id}/manualPrices?include=territory,inAppPurchasePricePoint&limit=50"
            )
            cur_map: dict[str, str] = {}
            for p in mp:
                tid = p.get("relationships", {}).get("territory", {}).get("data", {}).get("id")
                ppid = p.get("relationships", {}).get("inAppPurchasePricePoint", {}).get("data", {}).get("id")
                if tid and ppid:
                    cur_map[tid] = ppid
            if cur_map.get("USA") == usa_pt["id"] and cur_map.get("TUR") == tur_pt["id"]:
                needs_schedule = False
                print(f"    Price schedule already matches (USA=${usa_actual}, TUR=₺{tur_actual})")
        except HttpError as e:
            if e.status != 404:
                print(f"    Price schedule probe returned {e.status}; will post schedule")

        if needs_schedule:
            print(f"    Posting price schedule (base=USA ${usa_actual}, manual override TUR ₺{tur_actual})...")
            asc.post(
                "/v1/inAppPurchasePriceSchedules",
                {
                    "data": {
                        "type": "inAppPurchasePriceSchedules",
                        "relationships": {
                            "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                            "manualPrices": {
                                "data": [
                                    {"type": "inAppPurchasePrices", "id": "${usa_price}"},
                                    {"type": "inAppPurchasePrices", "id": "${tur_price}"},
                                ]
                            },
                        },
                    },
                    "included": [
                        {
                            "type": "inAppPurchasePrices",
                            "id": "${usa_price}",
                            "attributes": {"startDate": None},
                            "relationships": {
                                "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}},
                                "inAppPurchasePricePoint": {
                                    "data": {"type": "inAppPurchasePricePoints", "id": usa_pt["id"]}
                                },
                            },
                        },
                        {
                            "type": "inAppPurchasePrices",
                            "id": "${tur_price}",
                            "attributes": {"startDate": None},
                            "relationships": {
                                "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}},
                                "inAppPurchasePricePoint": {
                                    "data": {"type": "inAppPurchasePricePoints", "id": tur_pt["id"]}
                                },
                            },
                        },
                    ],
                },
            )
            print("    Price schedule applied!")

        summary["consumables"][pid] = {
            "id": iap_id,
            "usa_price": f"${usa_actual}",
            "tur_price": f"₺{tur_actual}",
            "tur_target": f"₺{spec['try']}",
        }

    return summary


# ==============================================================================
# GOOGLE PLAY DEVELOPER API v3
# ==============================================================================


class PlayClient:
    BASE = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PACKAGE_NAME}"

    def __init__(self, dry_run: bool = False):
        self.dry_run = dry_run
        sa = json.loads(PLAY_KEY_PATH.read_text(encoding="utf-8"))
        now = int(time.time())
        assertion = jwt.encode(
            {
                "iss": sa["client_email"],
                "scope": "https://www.googleapis.com/auth/androidpublisher",
                "aud": "https://oauth2.googleapis.com/token",
                "iat": now,
                "exp": now + 3600,
            },
            sa["private_key"],
            algorithm="RS256",
        )
        form = urllib.parse.urlencode(
            {"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": assertion}
        ).encode("utf-8")
        req = urllib.request.Request(
            "https://oauth2.googleapis.com/token",
            data=form,
            headers={"Content-Type": "application/x-www-form-urlencoded"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=20) as resp:
            self._tok = json.loads(resp.read().decode("utf-8"))["access_token"]

    def _headers(self) -> dict[str, str]:
        return {"Authorization": f"Bearer {self._tok}"}

    def req(self, method: str, path: str, payload: Any = None) -> tuple[int, Any]:
        if self.dry_run and method != "GET" and "convertRegionPrices" not in path:
            print(f"    [DRY-RUN PLAY {method}] {path}")
            return 200, {}
        return http_json(method, self.BASE + path, self._headers(), payload)


def provision_play(dry_run: bool) -> dict[str, Any]:
    print("\n=== GOOGLE PLAY ===")
    play = PlayClient(dry_run=dry_run)
    summary: dict[str, Any] = {"package_name": PACKAGE_NAME, "subscriptions": {}, "consumables": {}, "errors": []}

    def get_region_prices(usd: str, tr_try: str) -> tuple[str, dict[str, Any], dict[str, Any]]:
        _, conv = play.req("POST", "/pricing:convertRegionPrices", {"price": dec_to_play_money(usd, "USD")})
        rv = conv["regionVersion"]["version"]
        regions = dict(conv["convertedRegionPrices"])
        regions["TR"] = {
            "regionCode": "TR",
            "price": dec_to_play_money(tr_try, "TRY"),
        }
        other = conv["convertedOtherRegionsPrice"]
        return rv, regions, other

    # 1. Subscriptions
    for spec in SUBSCRIPTIONS:
        pid = spec["product_id"]
        bp_id = spec["base_plan_id"]
        print(f"\n  [Play Sub] {pid} (base plan: {bp_id})")
        try:
            rv, regions, other = get_region_prices(spec["usd"], spec["try"])
            regional_configs = [
                {
                    "regionCode": code,
                    "newSubscriberAvailability": True,
                    "price": info["price"],
                }
                for code, info in sorted(regions.items())
            ]
            sub_body = {
                "packageName": PACKAGE_NAME,
                "productId": pid,
                "listings": [
                    {
                        "languageCode": lmeta.get("play_locale", locale),
                        "title": lmeta["title"],
                        "description": lmeta["play_desc"],
                        "benefits": lmeta["benefits"],
                    }
                    for locale, lmeta in spec["localizations"].items()
                ],
                "basePlans": [
                    {
                        "basePlanId": bp_id,
                        "regionalConfigs": regional_configs,
                        "autoRenewingBasePlanType": {
                            "billingPeriodDuration": spec["play_period"],
                            "gracePeriodDuration": "P3D",
                            "accountHoldDuration": "P30D",
                            "resubscribeState": "RESUBSCRIBE_STATE_ACTIVE",
                            "prorationMode": "SUBSCRIPTION_PRORATION_MODE_CHARGE_ON_NEXT_BILLING_DATE",
                        },
                        "otherRegionsConfig": {
                            "usdPrice": other["usdPrice"],
                            "eurPrice": other["eurPrice"],
                            "newSubscriberAvailability": True,
                        },
                    }
                ],
            }

            exists = False
            bp_state = None
            try:
                _, cur = play.req("GET", f"/subscriptions/{pid}")
                exists = True
                for bp in cur.get("basePlans", []):
                    if bp.get("basePlanId") == bp_id:
                        bp_state = bp.get("state")
            except HttpError as e:
                if e.status != 404:
                    raise

            rv_q = urllib.parse.quote(rv, safe="")
            if not exists:
                print(f"    Creating subscription ({len(regional_configs)} regions, US=${spec['usd']}, TR=₺{spec['try']})...")
                play.req("POST", f"/subscriptions?productId={pid}&regionsVersion.version={rv_q}", sub_body)
            else:
                print(f"    Patching existing subscription ({len(regional_configs)} regions, state={bp_state})...")
                play.req(
                    "PATCH",
                    f"/subscriptions/{pid}?regionsVersion.version={rv_q}&updateMask=listings,basePlans",
                    sub_body,
                )

            if bp_state != "ACTIVE":
                print(f"    Activating base plan '{bp_id}'...")
                play.req("POST", f"/subscriptions/{pid}/basePlans/{bp_id}:activate", {})
                bp_state = "ACTIVE" if not dry_run else "DRY_RUN"

            summary["subscriptions"][pid] = {
                "base_plan_id": bp_id,
                "store_identifier": f"{pid}:{bp_id}",
                "state": bp_state,
                "regions": len(regional_configs),
                "us_price": f"${spec['usd']}",
                "tr_price": f"₺{spec['try']}",
                "region_version": rv,
            }
        except HttpError as e:
            print(f"    [PLAY ERROR] {pid}: {e}")
            summary["errors"].append({"product_id": pid, "status": e.status, "error": e.body})

    # 2. One-Time Consumables (new publishing API)
    for spec in CONSUMABLES:
        pid = spec["product_id"]
        print(f"\n  [Play OneTime] {pid}")
        try:
            rv, regions, other = get_region_prices(spec["usd"], spec["try"])
            regional_configs = [
                {
                    "regionCode": code,
                    "price": info["price"],
                    "availability": "AVAILABLE",
                }
                for code, info in sorted(regions.items())
            ]
            otp_body = {
                "packageName": PACKAGE_NAME,
                "productId": pid,
                "listings": [
                    {
                        "languageCode": lmeta.get("play_locale", locale),
                        "title": lmeta["title"],
                        "description": lmeta["play_desc"],
                    }
                    for locale, lmeta in spec["localizations"].items()
                ],
                "purchaseOptions": [
                    {
                        "purchaseOptionId": "default",
                        "buyOption": {
                            "legacyCompatible": True,
                            "multiQuantityEnabled": False,
                        },
                        "regionalPricingAndAvailabilityConfigs": regional_configs,
                        "newRegionsConfig": {
                            "availability": "AVAILABLE",
                            "usdPrice": other["usdPrice"],
                            "eurPrice": other["eurPrice"],
                        },
                    }
                ],
            }
            rv_q = urllib.parse.quote(rv, safe="")
            print(f"    Upserting one-time product ({len(regional_configs)} regions, US=${spec['usd']}, TR=₺{spec['try']})...")
            play.req(
                "PATCH",
                f"/onetimeproducts/{pid}?allowMissing=true&regionsVersion.version={rv_q}"
                "&updateMask=listings,purchaseOptions"
                "&latencyTolerance=PRODUCT_UPDATE_LATENCY_TOLERANCE_LATENCY_TOLERANT",
                otp_body,
            )

            # Check state and activate purchase option if needed
            po_state = "DRY_RUN"
            if not dry_run:
                _, cur = play.req("GET", f"/oneTimeProducts/{pid}")
                po_state = next(
                    (po.get("state") for po in cur.get("purchaseOptions", []) if po.get("purchaseOptionId") == "default"),
                    None,
                )
                if po_state != "ACTIVE":
                    print("    Activating purchase option 'default'...")
                    play.req(
                        "POST",
                        f"/oneTimeProducts/{pid}/purchaseOptions:batchUpdateStates",
                        {
                            "requests": [
                                {
                                    "activatePurchaseOptionRequest": {
                                        "packageName": PACKAGE_NAME,
                                        "productId": pid,
                                        "purchaseOptionId": "default",
                                        "latencyTolerance": "PRODUCT_UPDATE_LATENCY_TOLERANCE_LATENCY_TOLERANT",
                                    }
                                }
                            ]
                        },
                    )
                    po_state = "ACTIVE"

            summary["consumables"][pid] = {
                "purchase_option_id": "default",
                "state": po_state,
                "regions": len(regional_configs),
                "us_price": f"${spec['usd']}",
                "tr_price": f"₺{spec['try']}",
                "region_version": rv,
            }
        except HttpError as e:
            print(f"    [PLAY ERROR] {pid}: {e}")
            summary["errors"].append({"product_id": pid, "status": e.status, "error": e.body})

    return summary


# ==============================================================================
# REVENUECAT REST API v2
# ==============================================================================


class RcClient:
    BASE = f"https://api.revenuecat.com/v2/projects/{RC_PROJECT_ID}"

    def __init__(self, dry_run: bool = False):
        self.dry_run = dry_run
        self._key = RC_KEY_PATH.read_text(encoding="utf-8").strip()

    def req(self, method: str, path: str, payload: Any = None) -> tuple[int, Any]:
        if self.dry_run and method != "GET":
            print(f"    [DRY-RUN RC {method}] {path}")
            return 200, {"id": f"dry-{path.split('/')[-1]}"}
        return http_json(method, self.BASE + path, {"Authorization": f"Bearer {self._key}"}, payload)

    def list_all(self, path: str) -> list[dict[str, Any]]:
        items: list[dict[str, Any]] = []
        next_url: str | None = self.BASE + path
        while next_url:
            _, body = http_json("GET", next_url, {"Authorization": f"Bearer {self._key}"})
            items.extend(body.get("items", []))
            next_url = body.get("next_page")
        return items


def provision_rc(dry_run: bool) -> dict[str, Any]:
    print("\n=== REVENUECAT V2 ===")
    rc = RcClient(dry_run=dry_run)
    summary: dict[str, Any] = {
        "project_id": RC_PROJECT_ID,
        "apps": {},
        "public_sdk_keys": {},
        "products": {},
        "entitlement_id": RC_ENTITLEMENT_ID,
        "entitlement_attached_products": [],
        "offering_id": RC_OFFERING_ID,
        "packages": {},
        "webhook": None,
        "notes": [],
    }

    # 1. Apps
    apps = rc.list_all("/apps")
    play_app = next(
        (a for a in apps if a.get("type") == "play_store" and a.get("play_store", {}).get("package_name") == PACKAGE_NAME),
        None,
    )
    if not play_app:
        print(f"  Creating play_store app ({PACKAGE_NAME})...")
        _, play_app = rc.req(
            "POST",
            "/apps",
            {"name": "Ruella Android", "type": "play_store", "play_store": {"package_name": PACKAGE_NAME}},
        )
    else:
        print(f"  Found play_store app: {play_app['id']}")

    ios_app = next(
        (a for a in apps if a.get("type") == "app_store" and a.get("app_store", {}).get("bundle_id") == BUNDLE_ID),
        None,
    )
    if not ios_app:
        print(f"  Creating app_store app ({BUNDLE_ID})...")
        _, ios_app = rc.req(
            "POST",
            "/apps",
            {"name": "Ruella iOS", "type": "app_store", "app_store": {"bundle_id": BUNDLE_ID}},
        )
    else:
        print(f"  Found app_store app: {ios_app['id']}")

    summary["apps"] = {
        "play_store": play_app["id"],
        "app_store": ios_app["id"],
    }

    # Note app object keys (non-secret) so we know whether credential fields exist in V2 API
    summary["notes"].append(f"play_store_keys={sorted(play_app.get('play_store', {}).keys())}")
    summary["notes"].append(f"app_store_keys={sorted(ios_app.get('app_store', {}).keys())}")

    # Public SDK keys (safe to record & print)
    for label, app_obj in (("android", play_app), ("ios", ios_app)):
        if dry_run and str(app_obj["id"]).startswith("dry-"):
            continue
        keys = rc.list_all(f"/apps/{app_obj['id']}/public_api_keys")
        prod_keys = [k["key"] for k in keys if k.get("key")]
        if prod_keys:
            summary["public_sdk_keys"][label] = prod_keys[0]
            print(f"  Public SDK key ({label}): {prod_keys[0]}")

    # 2. Products (5 Play + 5 iOS = 10)
    existing_prods = rc.list_all("/products")
    prods_by_key = {(p["app_id"], p["store_identifier"]): p for p in existing_prods}

    def ensure_product(app_id: str, store_id: str, ptype_candidates: list[str], display_name: str) -> dict[str, Any]:
        found = prods_by_key.get((app_id, store_id))
        if found:
            print(f"  Found product {store_id} ({found['id']})")
            return found
        last_err: HttpError | None = None
        for ptype in ptype_candidates:
            try:
                print(f"  Creating product {store_id} (app={app_id}, type={ptype})...")
                _, created = rc.req(
                    "POST",
                    "/products",
                    {
                        "app_id": app_id,
                        "store_identifier": store_id,
                        "type": ptype,
                        "display_name": display_name,
                    },
                )
                prods_by_key[(app_id, store_id)] = created
                return created
            except HttpError as e:
                last_err = e
                if e.status in (400, 422) and "type" in e.body.lower():
                    continue
                raise
        assert last_err is not None
        raise last_err

    sub_prod_ids: list[str] = []
    pkg_products: dict[str, list[str]] = {}

    for spec in SUBSCRIPTIONS:
        p_store_id = f"{spec['product_id']}:{spec['base_plan_id']}"
        i_store_id = spec["product_id"]
        p_prod = ensure_product(play_app["id"], p_store_id, ["subscription"], spec["rc_display_name"])
        i_prod = ensure_product(ios_app["id"], i_store_id, ["subscription"], spec["rc_display_name"])
        sub_prod_ids.extend([p_prod["id"], i_prod["id"]])
        pkg_products[spec["rc_pkg_key"]] = [p_prod["id"], i_prod["id"]]
        summary["products"][f"play:{p_store_id}"] = p_prod["id"]
        summary["products"][f"ios:{i_store_id}"] = i_prod["id"]

    for spec in CONSUMABLES:
        sid = spec["product_id"]
        p_prod = ensure_product(play_app["id"], sid, ["consumable", "one_time"], spec["rc_display_name"])
        i_prod = ensure_product(ios_app["id"], sid, ["consumable", "one_time"], spec["rc_display_name"])
        pkg_products[spec["rc_pkg_key"]] = [p_prod["id"], i_prod["id"]]
        summary["products"][f"play:{sid}"] = p_prod["id"]
        summary["products"][f"ios:{sid}"] = i_prod["id"]

    # 3. Attach ONLY the 4 subscriptions to entitlement `ruella_plus`
    ent_prods = rc.list_all(f"/entitlements/{RC_ENTITLEMENT_ID}/products")
    ent_prod_ids = {p["id"] for p in ent_prods}
    to_attach_ent = [pid for pid in sub_prod_ids if pid not in ent_prod_ids]
    if to_attach_ent:
        print(f"  Attaching {len(to_attach_ent)} subscription products to entitlement {RC_ENTITLEMENT_ID}...")
        rc.req("POST", f"/entitlements/{RC_ENTITLEMENT_ID}/actions/attach_products", {"product_ids": to_attach_ent})
    else:
        print(f"  All 4 subscription products already attached to entitlement {RC_ENTITLEMENT_ID}")
    summary["entitlement_attached_products"] = sub_prod_ids

    # 4. Offering `default` packages (5 total)
    existing_pkgs = rc.list_all(f"/offerings/{RC_OFFERING_ID}/packages")
    pkgs_by_key = {p["lookup_key"]: p for p in existing_pkgs}

    all_specs = SUBSCRIPTIONS + CONSUMABLES
    for spec in all_specs:
        lkey = spec["rc_pkg_key"]
        pkg = pkgs_by_key.get(lkey)
        if not pkg:
            print(f"  Creating package '{lkey}' in offering {RC_OFFERING_ID}...")
            _, pkg = rc.req(
                "POST",
                f"/offerings/{RC_OFFERING_ID}/packages",
                {
                    "lookup_key": lkey,
                    "display_name": spec["rc_pkg_display"],
                    "position": spec["rc_position"],
                },
            )
            pkgs_by_key[lkey] = pkg
        else:
            print(f"  Found package '{lkey}' ({pkg['id']})")

        pkg_id = pkg["id"]
        summary["packages"][lkey] = pkg_id
        desired_pids = pkg_products[lkey]
        if not (dry_run and str(pkg_id).startswith("dry-")):
            attached = rc.list_all(f"/packages/{pkg_id}/products")
            attached_ids = {
                (p["product"]["id"] if isinstance(p.get("product"), dict) else p["id"])
                for p in attached
            }
            missing = [pid for pid in desired_pids if pid not in attached_ids]
            if missing:
                print(f"    Attaching {len(missing)} products to package '{lkey}'...")
                rc.req(
                    "POST",
                    f"/packages/{pkg_id}/actions/attach_products",
                    {
                        "products": [
                            {"product_id": pid, "eligibility_criteria": "all"} for pid in missing
                        ]
                    },
                )
            else:
                print(f"    Products already attached to package '{lkey}'")

    # 5. Webhook integration
    wh_secret = ensure_webhook_secret()
    existing_wh = rc.list_all("/integrations/webhooks")
    wh = next((w for w in existing_wh if w.get("url") == WEBHOOK_URL), None)
    if not wh:
        print(f"  Creating webhook integration -> {WEBHOOK_URL}...")
        try:
            _, wh = rc.req(
                "POST",
                "/integrations/webhooks",
                {
                    "name": "Ruella Cloud Run API",
                    "url": WEBHOOK_URL,
                    "authorization_header": f"Bearer {wh_secret}",
                },
            )
        except HttpError as e:
            if e.status in (400, 422) and "environment" in e.body.lower():
                _, wh = rc.req(
                    "POST",
                    "/integrations/webhooks",
                    {
                        "name": "Ruella Cloud Run API",
                        "url": WEBHOOK_URL,
                        "authorization_header": f"Bearer {wh_secret}",
                        "environment": "both",
                    },
                )
            else:
                print(f"    [RC WEBHOOK ERROR] HTTP {e.status}: {e.body}")
                summary["notes"].append(f"webhook_error={e.status}:{e.body}")
                wh = None
    else:
        print(f"  Found existing webhook integration: {wh.get('id')}")

    if wh:
        summary["webhook"] = {
            "id": wh.get("id"),
            "name": wh.get("name"),
            "url": wh.get("url"),
            "environment": wh.get("environment"),
        }

    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description="Provision Ruella store SKUs and RevenueCat V2.")
    parser.add_argument("--only", choices=("asc", "play", "rc", "all"), default="all")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--summary-out", default="")
    args = parser.parse_args()

    out: dict[str, Any] = {"dry_run": args.dry_run}
    rc_exit = 0

    if args.only in ("asc", "all"):
        try:
            out["asc"] = provision_asc(args.dry_run)
        except HttpError as e:
            print(f"\n[ASC FAILED] {e}")
            out["asc_error"] = {"status": e.status, "body": e.body}
            rc_exit = 1

    if args.only in ("play", "all"):
        try:
            out["play"] = provision_play(args.dry_run)
        except HttpError as e:
            print(f"\n[PLAY FAILED] {e}")
            out["play_error"] = {"status": e.status, "body": e.body}
            rc_exit = 1

    if args.only in ("rc", "all"):
        try:
            out["rc"] = provision_rc(args.dry_run)
        except HttpError as e:
            print(f"\n[RC FAILED] {e}")
            out["rc_error"] = {"status": e.status, "body": e.body}
            rc_exit = 1

    print("\n=== SUMMARY JSON (NO SECRETS) ===")
    text = json.dumps(out, indent=2, ensure_ascii=False)
    print(text)
    if args.summary_out:
        Path(args.summary_out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.summary_out).write_text(text, encoding="utf-8")
    return rc_exit


if __name__ == "__main__":
    sys.exit(main())
