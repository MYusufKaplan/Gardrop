# Ruella Content Factory (`$0` Vertex AI)

Automated editorial marketing pipeline powered by your **Gemini subscription** (English copy + Nano Banana image generation), **local Chrome + Pillow + FFmpeg rendering**, and our **live official publishing accounts** — with zero Vertex AI usage and zero paid third-party schedulers.

## Brand & Launch Defaults
- **Brand:** Ruella (`@ruellaapp`, [BRAND.md](file:///home/myusuf/Projects/Gardrop/docs/BRAND.md))
- **Domain / Email:** `https://ruella.app` · `admin@ruella.app`
- **Launch language:** **English (`en`)** across Pinterest, Instagram, and YouTube Shorts (optional Turkish boards can be added later inside `tools/marketing/channels.json`)
- **Brand marks:** `assets/branding/ruella_monogram_transparent.png` (dark espresso surfaces), `assets/branding/ruella_monogram_ink_transparent.png` (light/stone surfaces), `assets/branding/youtube_banner_2560x1440.png`
- **Credentials location:** strictly outside git in **`~/.config/ruella/social/`** (`chmod 700` dir, `chmod 600` files). Never printed, logged, or committed.
- **Copy rule:** Never use "Atelier", "Atelier Archive", "Warm Atelier", or "Atölye" in eyebrows, headlines, captions, alt text, or image prompts (enforced by unit tests).

## Connected Channels (`tools/marketing/channels.json`)

| Channel | Provider | Status | Account / Target IDs |
| --- | --- | --- | --- |
| **Pinterest** | Zernio API v1 (Slot 1/2, free tier) | **LIVE** | `@ruellaapp` (`6b3559e5ca7bd5db0dfe117b`) · 4 public EN boards (`capsule`, `color_harmony`, `modest`, `smart_closet`) |
| **Instagram** | Direct Meta Graph API (`graph.facebook.com/v22.0`) | **LIVE** | `@ruellaapp` (`17841465504059780`), non-expiring Business Integration System User token |
| **YouTube Shorts** | Direct YouTube Data API v3 | **LIVE** | `Ruella` (`@ruellaapp`, `UChee-l2AYoaRaQJlg2AIa4w`) Brand Channel |
| **TikTok** | Zernio API v1 (Slot 2/2 ready) | **Deferred (~30d)** | Toggle `enabled: true` + `account_id` in `channels.json` once connected |

### Pinterest Board Map
- `capsule` → `Capsule Wardrobe Ideas` (`272679021128126727`)
- `color_harmony` → `Color Harmony Guide` (`272679021128126736`)
- `modest` → `Modest Outfit Inspiration` (`272679021128126732`)
- `smart_closet` → `Smart Closet Tips` (`272679021128126741`, default)

### Instagram Public Media Hosting
Meta's `graph.facebook.com/v22.0/{ig_user_id}/media` requires publicly reachable HTTPS URLs. By default (`media_host: "zernio_presign"`), `publish.py` uploads each file through Zernio `POST /api/v1/media/presign` and passes the returned `publicUrl` to Meta — without touching or exposing our private `ruella-media-prod` GCS bucket. You can optionally switch `media_host` to `"gcs_public"` with a dedicated public marketing bucket.

## One-Time OAuth Helpers (Local or Remote over Tailscale SSH)

### YouTube Shorts (`@ruellaapp` Brand Channel)
```bash
# On this PC:
python3 tools/marketing/youtube_auth.py

# From your work Mac (no monitor / no secrets copied to Mac):
ssh -L 8765:127.0.0.1:8765 myusuf@100.95.75.101 \
  "python3 -u /home/myusuf/Projects/Gardrop/tools/marketing/youtube_auth.py --no-browser --port 8765"
```

Select the **`Ruella` (`@ruellaapp`) Brand Channel** when prompted in your browser. This writes refreshable tokens to `~/.config/ruella/social/youtube_token.json` (`chmod 600`) and verifies the channel ID/title without printing any secrets.

### Instagram Re-Auth (e.g., adding `instagram_manage_insights`)
```bash
# From your work Mac (no monitor / no secrets copied to Mac):
ssh -L 8766:127.0.0.1:8766 myusuf@100.95.75.101 \
  "python3 -u /home/myusuf/Projects/Gardrop/tools/marketing/instagram_auth.py --no-browser --port 8766"

# Or if your Meta Valid OAuth Redirect URI is a custom HTTPS URL:
python3 tools/marketing/instagram_auth.py --no-browser --manual --redirect-uri https://ruella.app/callback
```

Updates only `access_token` inside `~/.config/ruella/social/instagram.json` (`chmod 600`) and prints the verified scopes without printing the token.

## Everyday Commands

```bash
# 1. Verify unit tests (zero Vertex AI imports, zero secret leaks)
python3 -m unittest discover -s tools/marketing -p "test_*.py" -v

# 2. Render a weekly batch locally
python3 tools/marketing/render_factory.py \
  --plan tools/marketing/week_sample.json \
  --assets build/marketing/weeks/sample-week/assets \
  --out build/marketing/weeks/sample-week/out

# 3. Read-only live auth check (prints no tokens)
python3 tools/marketing/publish.py --check-auth

# 4. Safe dry-run (default mode; never posts)
python3 tools/marketing/publish.py \
  --manifest build/marketing/weeks/sample-week/out/manifest_rendered.json \
  --dry-run

# 5. Publish live once approved (YouTube defaults to unlisted; pass --youtube-privacy public when ready; --respect-schedule defers future IG posts)
python3 tools/marketing/publish.py \
  --manifest build/marketing/weeks/sample-week/out/manifest_rendered.json \
  --publish [--respect-schedule]

# 6. Auto-dispatch due approved items (requires out/.approved marker inside each week folder)
python3 tools/marketing/publish.py --dispatch-due --dry-run
python3 tools/marketing/publish.py --dispatch-due --publish --youtube-privacy public

# Install boot-persistent 15-minute dispatcher timer (systemd --user)
cp tools/marketing/ruella-marketing-dispatcher.service tools/marketing/ruella-marketing-dispatcher.timer ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now ruella-marketing-dispatcher.timer
systemctl --user status ruella-marketing-dispatcher.timer
journalctl --user -u ruella-marketing-dispatcher -f

# 7. Run the local read-only Content Factory Dashboard (persistent systemd --user service)
cp tools/marketing/ruella-marketing-dashboard.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now ruella-marketing-dashboard.service
systemctl --user status ruella-marketing-dashboard.service
systemctl --user restart ruella-marketing-dashboard.service
systemctl --user stop ruella-marketing-dashboard.service
journalctl --user -u ruella-marketing-dashboard -f
# Local:     http://localhost:8787
# Tailscale: http://100.95.75.101:8787
```

> **`published_log.json`** is saved beside `manifest_rendered.json` keyed by `platform:content_id` (storing only timestamps and non-sensitive post IDs/URLs) so reruns never double-post.

## Enabling TikTok Later (Zero Code Rewrite)
1. Connect `@ruellaapp` on TikTok to **Zernio free slot 2/2**.
2. Copy its Zernio `account_id` into `tools/marketing/channels.json` under `tiktok.account_id`.
3. Change `tiktok.enabled` from `false` to `true` and adjust `tiktokSettings` if desired.
