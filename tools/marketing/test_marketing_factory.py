#!/usr/bin/env python3
"""Tests for Ruella's English-default content factory, Zernio/Meta/YouTube publishers, and security invariants."""
from __future__ import annotations

import json
import os
import pathlib
import stat
import subprocess
import sys
import tempfile
import unittest

from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import dashboard  # noqa: E402
import instagram_auth  # noqa: E402
import publish  # noqa: E402
import render_factory  # noqa: E402
import youtube_auth  # noqa: E402


class MarketingFactoryTests(unittest.TestCase):
    def test_zero_vertex_imports_and_zero_hardcoded_secrets(self) -> None:
        forbidden_imports = ("aiplatform", "google.genai", "google.generativeai", "vertexai")
        forbidden_secret_prefixes = ("EAAV", "GOCSPX-", "sk_live_", "sk_test_")
        for f in list(HERE.glob("*.py")) + list(HERE.glob("*.json")):
            if f.name == pathlib.Path(__file__).name:
                continue
            src = f.read_text(encoding="utf-8")
            if f.suffix == ".py":
                for term in forbidden_imports:
                    self.assertNotIn(term, src, f"Forbidden import/ref '{term}' in {f.name}")
            for prefix in forbidden_secret_prefixes:
                self.assertNotIn(prefix, src, f"Potential secret prefix '{prefix}' in {f.name}")

    def test_channels_config_invariants(self) -> None:
        cfg = publish.load_channels(HERE / "channels.json")
        self.assertEqual(cfg["brand"]["default_lang"], "en")
        self.assertEqual(cfg["brand"]["domain"], "https://ruella.app")
        self.assertEqual(cfg["brand"]["email"], "admin@ruella.app")
        self.assertEqual(cfg["pinterest"]["account_id"], "6b3559e5ca7bd5db0dfe117b")
        self.assertEqual(len(cfg["pinterest"]["boards"]), 4)
        self.assertEqual(cfg["instagram"]["api_base"], "https://graph.facebook.com/v22.0")
        self.assertEqual(cfg["instagram"]["ig_user_id"], "17841465504059780")
        self.assertFalse(cfg["tiktok"]["enabled"])
        self.assertEqual(cfg["tiktok"]["provider"], "zernio")

    def test_safe_rich_text_escapes_scripts_keeps_em_and_br(self) -> None:
        out = render_factory.safe_rich_text("A <script>alert(1)</script><br><em>calm</em>")
        self.assertNotIn("<script>", out)
        self.assertIn("&lt;script&gt;", out)
        self.assertIn("<br>", out)
        self.assertIn("<em>calm</em>", out)

    def test_payload_builders_and_redaction(self) -> None:
        self.assertEqual(
            publish._redact("https://graph.facebook.com/v22.0/me?access_token=SECRET123&fields=id"),
            "https://graph.facebook.com/v22.0/me?access_token=[REDACTED]&fields=id",
        )

        presign = publish.build_zernio_presign_payload("pin.jpg", "image/jpeg", 12345)
        self.assertEqual(presign, {"filename": "pin.jpg", "contentType": "image/jpeg", "size": 12345})

        pin_payload = publish.build_zernio_pinterest_payload(
            {
                "id": "pin-1",
                "title": "T" * 150,
                "description": "Calm capsule guide",
                "alt_text": "Flat-lay image",
                "link": "https://ruella.app",
                "schedule": "2099-01-01T12:00:00Z",
            },
            "6b3559e5ca7bd5db0dfe117b",
            "272679021128126727",
            "https://media.zernio.com/pin.jpg",
        )
        plat = pin_payload["platforms"][0]
        self.assertEqual(plat["platform"], "pinterest")
        self.assertEqual(plat["accountId"], "6b3559e5ca7bd5db0dfe117b")
        self.assertEqual(plat["platformSpecificData"]["boardId"], "272679021128126727")
        self.assertEqual(len(plat["platformSpecificData"]["title"]), 100)
        self.assertEqual(plat["platformSpecificData"]["altText"], "Flat-lay image")
        self.assertEqual(pin_payload["scheduledFor"], "2099-01-01T12:00:00Z")

        tt_payload = publish.build_zernio_tiktok_payload(
            {"id": "reel-1", "caption": "Hello", "tags": ["ruella"]},
            "tt_acct_999",
            "https://media.zernio.com/reel.mp4",
            {"tiktokSettings": {"privacy_level": "SELF_ONLY", "allow_comment": True}},
            publish_now=True,
        )
        self.assertTrue(tt_payload["publishNow"])
        self.assertEqual(
            tt_payload["platforms"][0]["platformSpecificData"]["tiktokSettings"]["privacy_level"],
            "SELF_ONLY",
        )

        ig = publish.build_instagram_container_params(
            {"caption": "Hello", "tags": ["ruella", "#style"]},
            "https://media.zernio.com/v.mp4",
            media_kind="REELS",
        )
        self.assertEqual(ig["media_type"], "REELS")
        self.assertEqual(ig["share_to_feed"], "true")
        self.assertIn("#ruella #style", ig["caption"])

        yt = publish.build_youtube_metadata(
            {"title": "Bed to Studio", "caption": "Desc", "tags": ["capsule"], "lang": "en"}
        )
        self.assertIn("#Shorts", yt["snippet"]["title"])
        self.assertEqual(yt["snippet"]["defaultLanguage"], "en")
        self.assertEqual(yt["snippet"]["categoryId"], "26")
        self.assertEqual(yt["status"]["privacyStatus"], "unlisted")

        self.assertEqual(publish.compute_tiktok_chunks(5_000_000), [(0, 4_999_999)])
        self.assertEqual(
            publish.compute_tiktok_chunks(25_000_000, chunk_size=10_000_000),
            [(0, 9_999_999), (10_000_000, 24_999_999)],
        )

    def test_youtube_auth_url_and_chmod_600_token_save(self) -> None:
        client = {
            "client_id": "test-client-id.apps.googleusercontent.com",
            "client_secret": "placeholder",
            "auth_uri": "https://accounts.google.com/o/oauth2/auth",
            "token_uri": "https://oauth2.googleapis.com/token",
        }
        url = youtube_auth.build_auth_url(client, "http://localhost:4321", "state123")
        self.assertIn("access_type=offline", url)
        self.assertIn("select_account", url)
        self.assertIn("consent", url)
        self.assertIn("youtube.upload", url)
        self.assertIn("youtube.readonly", url)
        self.assertIn("state=state123", url)

        with tempfile.TemporaryDirectory() as tmp:
            tk_path = pathlib.Path(tmp) / "sub" / "youtube_token.json"
            youtube_auth.save_token_file(
                tk_path,
                {"access_token": "a", "refresh_token": "r", "expires_in": 3600},
            )
            mode = stat.S_IMODE(os.stat(tk_path).st_mode)
            self.assertEqual(mode, 0o600)
            saved = json.loads(tk_path.read_text(encoding="utf-8"))
            self.assertEqual(saved["refresh_token"], "r")

    def test_instagram_auth_url_extract_and_chmod_600_update(self) -> None:
        cfg = {
            "app_id": "1504693795107316",
            "app_secret": "placeholder_secret",
            "config_id": "999888777",
        }
        url = instagram_auth.build_auth_url(cfg, "http://localhost:8766/callback", "st_abc")
        self.assertIn("config_id=999888777", url)
        self.assertIn("auth_type=rerequest", url)
        self.assertIn("override_default_response_type=true", url)
        self.assertIn("state=st_abc", url)
        self.assertNotIn("placeholder_secret", url)

        code = instagram_auth.extract_code_from_input(
            "http://localhost:8766/callback?code=CODE_XYZ&state=st_abc",
            expected_state="st_abc",
        )
        self.assertEqual(code, "CODE_XYZ")
        with self.assertRaises(RuntimeError):
            instagram_auth.extract_code_from_input(
                "http://localhost:8766/callback?code=CODE_XYZ&state=wrong",
                expected_state="st_abc",
            )

        with tempfile.TemporaryDirectory() as tmp:
            ig_path = pathlib.Path(tmp) / "social" / "instagram.json"
            ig_path.parent.mkdir(parents=True)
            ig_path.write_text(
                json.dumps({**cfg, "access_token": "old_token"}),
                encoding="utf-8",
            )
            instagram_auth.save_instagram_token(ig_path, "new_token_val")
            mode = stat.S_IMODE(os.stat(ig_path).st_mode)
            self.assertEqual(mode, 0o600)
            saved = json.loads(ig_path.read_text(encoding="utf-8"))
            self.assertEqual(saved["app_id"], "1504693795107316")
            self.assertEqual(saved["app_secret"], "placeholder_secret")
            self.assertEqual(saved["config_id"], "999888777")
            self.assertEqual(saved["access_token"], "new_token_val")

    def test_render_and_dry_run_with_tiktok_toggle_and_idempotency(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            assets = root / "assets"
            out = root / "out"
            assets.mkdir()
            Image.new("RGB", (600, 800), (185, 149, 106)).save(assets / "sample_a.png")
            Image.new("RGB", (600, 800), (236, 231, 222)).save(assets / "sample_b.png")

            plan = {
                "week": "unit-test-en",
                "pins": [
                    {
                        "id": "pin-t",
                        "board_key": "capsule",
                        "layout": "editorial_lookbook",
                        "theme": "light",
                        "eyebrow": "TEST",
                        "headline": "Calm <em>style</em>",
                        "image": "sample_a.png",
                        "swatches": [{"hex": "#B5654D", "name": "Terracotta"}],
                        "caption": "Short note.",
                        "pin_title": "Test Pin",
                        "pin_description": "Test desc",
                    }
                ],
                "carousels": [
                    {
                        "id": "car-t",
                        "caption": "Test carousel",
                        "tags": ["ruella"],
                        "slides": [
                            {
                                "kind": "cover",
                                "headline": "Title <em>1</em>",
                                "body": "Subtitle",
                                "image": "sample_a.png",
                            },
                            {
                                "kind": "cta",
                                "headline": "Rediscover your <em>wardrobe</em>",
                                "body": "Try it free",
                            },
                        ],
                    }
                ],
                "reels": [
                    {
                        "id": "reel-t",
                        "title": "Test Reel",
                        "caption": "Caption",
                        "tags": ["ruella"],
                        "platforms": ["instagram", "youtube", "tiktok"],
                        "scenes": [
                            {
                                "kind": "hook",
                                "theme": "espresso",
                                "duration": 1.4,
                                "headline": "Hello <em>Ruella</em>",
                            },
                            {
                                "kind": "cta",
                                "theme": "espresso",
                                "duration": 1.4,
                                "transition": "fade",
                                "headline": "Start <em>now</em>",
                            },
                        ],
                    }
                ],
            }
            plan_path = root / "plan.json"
            plan_path.write_text(json.dumps(plan), encoding="utf-8")

            rendered = render_factory.render_plan(plan_path, assets, out)
            self.assertEqual(rendered["pins"][0]["lang"], "en")
            self.assertEqual(rendered["carousels"][0]["lang"], "en")
            self.assertEqual(rendered["reels"][0]["lang"], "en")

            with Image.open(rendered["pins"][0]["file"]) as im:
                self.assertEqual(im.size, (1000, 1500))
                self.assertEqual(im.mode, "RGB")
            for f in rendered["carousels"][0]["files"]:
                with Image.open(f) as im:
                    self.assertEqual(im.size, (1080, 1350))
                    self.assertEqual(im.mode, "RGB")

            mp4 = pathlib.Path(rendered["reels"][0]["file"])
            probe = json.loads(
                subprocess.check_output(
                    [
                        "ffprobe",
                        "-v",
                        "error",
                        "-show_entries",
                        "stream=codec_type,codec_name,width,height",
                        "-of",
                        "json",
                        str(mp4),
                    ],
                    text=True,
                )
            )
            streams = {s["codec_type"]: s for s in probe["streams"]}
            self.assertEqual(streams["video"]["codec_name"], "h264")
            self.assertEqual(streams["video"]["width"], 1080)
            self.assertEqual(streams["video"]["height"], 1920)
            self.assertEqual(streams["audio"]["codec_name"], "aac")

            # Live channels.json has TikTok disabled -> 1 pin + 1 car + 1 IG reel + 1 YT short = 4 processed, 1 skipped
            dry = publish.run_publisher(
                out / "manifest_rendered.json",
                "all",
                channels_path=HERE / "channels.json",
                publish=False,
            )
            self.assertEqual(dry["processed"], 4)
            self.assertEqual(dry["skipped"], 1)

            # Toggling TikTok enabled=true + account_id activates it with zero code change
            enabled_cfg = publish.load_channels(HERE / "channels.json")
            enabled_cfg["tiktok"]["enabled"] = True
            enabled_cfg["tiktok"]["account_id"] = "tt_live_123"
            custom_channels = root / "channels_tiktok_on.json"
            custom_channels.write_text(json.dumps(enabled_cfg), encoding="utf-8")
            (out / "published_log.json").write_text(
                json.dumps({"pinterest:pin-t": {"published_at": "2026-12-30T00:00:00Z"}}),
                encoding="utf-8",
            )
            dry2 = publish.run_publisher(
                out / "manifest_rendered.json",
                "all",
                channels_path=custom_channels,
                publish=False,
            )
            self.assertEqual(dry2["processed"], 4)  # car + IG reel + YT short + TT video
            self.assertEqual(dry2["skipped"], 1)    # pinterest:pin-t already published

    def test_dashboard_path_safety_and_aggregation_no_secrets(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            weeks_dir = root / "weeks"
            out_dir = weeks_dir / "sample" / "out"
            out_dir.mkdir(parents=True)
            img = out_dir / "pin.jpg"
            Image.new("RGB", (100, 100), (250, 248, 244)).save(img)
            outside = root / "secret.json"
            outside.write_text('{"api_key":"TOP_SECRET_VALUE"}', encoding="utf-8")

            # Strict path traversal protection
            self.assertIsNotNone(dashboard._safe_resolve_under(weeks_dir, "sample/out/pin.jpg"))
            self.assertIsNone(dashboard._safe_resolve_under(weeks_dir, "../secret.json"))
            self.assertIsNone(dashboard._safe_resolve_under(weeks_dir, "sample/../../secret.json"))
            self.assertIsNone(dashboard._safe_resolve_under(weeks_dir, "/etc/passwd"))

            (out_dir / "manifest_rendered.json").write_text(
                json.dumps(
                    {
                        "week": "sample-en",
                        "pins": [
                            {
                                "id": "pin-1",
                                "board_key": "modest",
                                "title": "Modest Pin",
                                "description": "Desc",
                                "file": str(img),
                                "schedule": "2027-01-05T12:00:00Z",
                            }
                        ],
                        "carousels": [],
                        "reels": [],
                    }
                ),
                encoding="utf-8",
            )
            (out_dir / "published_log.json").write_text(
                json.dumps({"pinterest:pin-1": {"published_at": "2026-12-31T03:00:00Z", "summary": {"status": "scheduled"}}}),
                encoding="utf-8",
            )

            data = dashboard.collect_dashboard_data(
                channels_path=HERE / "channels.json",
                creds_dir=root / "no_creds",
                weeks_dir=weeks_dir,
                zernio_data={
                    "status": "ok",
                    "username": "@ruellaapp",
                    "boards_count": 4,
                    "scheduled": [
                        {
                            "id": "z1",
                            "platform": "pinterest",
                            "status": "scheduled",
                            "title": "Pin 1",
                            "caption": "Cap",
                            "board": "Modest Outfit Inspiration",
                            "scheduled_for": "2027-01-05T12:00:00Z",
                            "published_at": "",
                            "thumb_url": "",
                            "post_url": "",
                            "metrics": {"views": 0, "likes": 0, "comments": 0, "saves": 0, "clicks": 0, "shares": 0},
                        }
                    ],
                    "published": [
                        {
                            "id": "z2",
                            "platform": "pinterest",
                            "status": "published",
                            "title": "Pin 0",
                            "caption": "Cap",
                            "board": "Capsule Wardrobe Ideas",
                            "scheduled_for": "",
                            "published_at": "2026-12-31T03:00:00Z",
                            "thumb_url": "",
                            "post_url": "https://pinterest.com/pin/1",
                            "metrics": {"views": 120, "likes": 5, "comments": 1, "saves": 12, "clicks": 4, "shares": 0},
                        }
                    ],
                    "failed": [],
                    "error": "",
                },
                ig_data={
                    "status": "ok",
                    "profile": {"id": "17841465504059780", "username": "@ruellaapp", "followers_count": 10, "media_count": 1},
                    "posts": [
                        {
                            "id": "ig1",
                            "platform": "instagram",
                            "status": "published",
                            "media_type": "REELS",
                            "title": "Reel",
                            "caption": "Cap",
                            "published_at": "2026-12-31T03:10:00Z",
                            "thumb_url": "",
                            "post_url": "https://instagram.com/reel/1",
                            "metrics": {"views": 300, "likes": 20, "comments": 3, "saves": 8, "clicks": 0, "shares": 2},
                        }
                    ],
                    "insights_available": True,
                    "insights_note": "",
                    "error": "",
                },
                yt_data={
                    "status": "needs_oauth",
                    "channel": {"handle": "@ruellaapp"},
                    "videos": [],
                    "action": "python3 tools/marketing/youtube_auth.py",
                    "error": "",
                },
            )
            self.assertEqual(data["kpis"]["published_count"], 2)
            self.assertEqual(data["kpis"]["scheduled_count"], 1)
            self.assertEqual(data["kpis"]["total_views_impressions"], 420)
            self.assertEqual(data["kpis"]["total_engagement"], 55)
            self.assertEqual(data["channels"]["youtube"]["status"], "needs_oauth")
            self.assertEqual(data["channels"]["tiktok"]["status"], "deferred")
            serialized = json.dumps(data)
            self.assertNotIn("TOP_SECRET_VALUE", serialized)
            self.assertNotIn("access_token", serialized)
            self.assertNotIn("api_key", serialized)

    def test_youtube_schedule_metadata_and_respect_schedule_deferral(self) -> None:
        future_iso = "2099-06-15T16:30:00Z"
        sched_meta = publish.build_youtube_metadata(
            {"title": "Scheduled Short", "caption": "Desc", "schedule": future_iso},
            privacy_status="public",
            publish_now=False,
        )
        self.assertEqual(sched_meta["status"]["privacyStatus"], "private")
        self.assertEqual(sched_meta["status"]["publishAt"], future_iso)

        now_meta = publish.build_youtube_metadata(
            {"title": "Immediate Short", "caption": "Desc", "schedule": future_iso},
            privacy_status="public",
            publish_now=True,
        )
        self.assertEqual(now_meta["status"]["privacyStatus"], "public")
        self.assertNotIn("publishAt", now_meta["status"])

        summary = publish._sanitize_response_summary(
            "youtube",
            {"id": "yt123", "status": {"privacyStatus": "private", "publishAt": future_iso}},
        )
        self.assertEqual(summary["status"], "scheduled")
        self.assertEqual(summary["url"], "https://www.youtube.com/shorts/yt123")
        self.assertEqual(summary["publishAt"], future_iso)

        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            manifest_path = root / "manifest_rendered.json"
            manifest_path.write_text(
                json.dumps(
                    {
                        "week": "sched-test",
                        "pins": [{"id": "pin-1", "title": "P", "description": "D", "file": str(root / "p.jpg"), "schedule": future_iso}],
                        "carousels": [{"id": "car-1", "caption": "C", "files": [str(root / "c.jpg")], "schedule": future_iso}],
                        "reels": [{"id": "reel-1", "title": "R", "caption": "RC", "file": str(root / "r.mp4"), "platforms": ["instagram", "youtube", "tiktok"], "schedule": future_iso}],
                    }
                ),
                encoding="utf-8",
            )
            res = publish.run_publisher(
                manifest_path,
                "all",
                channels_path=HERE / "channels.json",
                publish=False,
                respect_schedule=True,
                youtube_privacy="public",
            )
            keys = [r["key"] for r in res["results"]]
            self.assertIn("pinterest:pin-1", keys)
            self.assertIn("youtube:reel-1", keys)
            self.assertNotIn("instagram:car-1", keys)
            self.assertNotIn("instagram:reel-1", keys)
            self.assertEqual(res["processed"], 2)
            self.assertEqual(res["skipped"], 3)  # 2 deferred IG + 1 disabled TikTok

    def test_dispatch_due_weeks_approval_and_dashboard_merge(self) -> None:
        future_iso = "2099-07-01T16:00:00Z"
        past_iso = "2025-01-01T16:00:00Z"
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            weeks_dir = root / "weeks"
            # Unapproved week (should be ignored by dispatcher and local_queued)
            unapp = weeks_dir / "w-draft" / "out"
            unapp.mkdir(parents=True)
            (unapp / "manifest_rendered.json").write_text(
                json.dumps(
                    {
                        "week": "draft",
                        "pins": [{"id": "p-draft", "title": "D", "description": "D", "file": str(unapp / "p.jpg"), "schedule": past_iso}],
                        "carousels": [{"id": "c-draft", "caption": "Draft", "files": [], "schedule": future_iso}],
                        "reels": [],
                    }
                ),
                encoding="utf-8",
            )
            # Approved week with 1 due, 1 already-published due, and 1 future IG carousel
            app = weeks_dir / "w-live" / "out"
            app.mkdir(parents=True)
            img = app / "c1.jpg"
            Image.new("RGB", (64, 64), (250, 248, 244)).save(img)
            (app / ".approved").write_text('{"approved_at":"2027-01-02T00:00:00Z"}', encoding="utf-8")
            (app / "manifest_rendered.json").write_text(
                json.dumps(
                    {
                        "week": "live",
                        "pins": [],
                        "carousels": [
                            {"id": "c-done", "caption": "Done", "files": [str(img)], "schedule": past_iso},
                            {"id": "c-due", "caption": "Due now", "files": [str(img)], "schedule": past_iso},
                            {"id": "c-future", "caption": "Future carousel", "files": [str(img)], "schedule": future_iso},
                        ],
                        "reels": [],
                    }
                ),
                encoding="utf-8",
            )
            (app / "published_log.json").write_text(
                json.dumps({"instagram:c-done": {"published_at": "2025-01-01T16:05:00Z"}}),
                encoding="utf-8",
            )

            disp = publish.dispatch_due_weeks(
                weeks_dir,
                channels_path=HERE / "channels.json",
                publish=False,
            )
            self.assertEqual(disp["weeks_checked"], 1)
            self.assertEqual(disp["processed"], 1)  # only c-due
            self.assertEqual(disp["skipped"], 2)    # c-done + c-future
            self.assertEqual(disp["errors"], [])

            data = dashboard.collect_dashboard_data(
                channels_path=HERE / "channels.json",
                creds_dir=root / "no_creds",
                weeks_dir=weeks_dir,
                zernio_data={"status": "ok", "username": "@ruellaapp", "boards_count": 4, "scheduled": [], "published": [], "failed": [], "error": ""},
                ig_data={"status": "ok", "profile": {"username": "@ruellaapp", "followers_count": 0, "media_count": 0}, "posts": [], "insights_available": True, "insights_note": "", "error": ""},
                yt_data={
                    "status": "ok",
                    "channel": {"title": "Ruella", "subscribers": 0},
                    "videos": [],
                    "scheduled": [
                        {
                            "id": "yt-sched-1",
                            "platform": "youtube",
                            "status": "scheduled",
                            "media_type": "SHORT",
                            "title": "Future Short",
                            "caption": "Cap",
                            "post_url": "https://www.youtube.com/shorts/yt-sched-1",
                            "thumb_url": "",
                            "scheduled_for": "2099-06-20T16:30:00Z",
                            "published_at": "",
                            "metrics": {"views": 0, "likes": 0, "comments": 0, "saves": 0, "shares": 0, "clicks": 0},
                        }
                    ],
                    "action": "",
                    "error": "",
                },
            )
            sched_ids = [s["id"] for s in data["scheduled"]]
            self.assertEqual(sched_ids, ["yt-sched-1", "c-future"])
            self.assertNotIn("c-draft", sched_ids)
            self.assertEqual(data["scheduled"][1]["status"], "queued_local")
            self.assertEqual(data["kpis"]["scheduled_count"], 2)
            self.assertNotIn("access_token", json.dumps(data))

    def test_marketing_plans_avoid_banned_atelier_jargon(self) -> None:
        plan_files = [HERE / "week_sample.json", *sorted((HERE / "weeks").glob("*.json"))]
        self.assertTrue(plan_files, "Expected at least one marketing plan JSON")
        for plan_file in plan_files:
            text = plan_file.read_text(encoding="utf-8").lower()
            for banned in ("atelier", "atölye"):
                self.assertNotIn(
                    banned,
                    text,
                    f"Banned brand jargon '{banned}' found in {plan_file.name}",
                )


if __name__ == "__main__":
    unittest.main()
