# Ruella — Production GCP, Firebase & Domain Infrastructure

## Architecture

```
ruella.app / api.ruella.app (Cloudflare DNS, DNS-only)
        │ A / AAAA → Cloud Run apex (ruella.app)
        │ CNAME → ghs.googlehosted.com (api.ruella.app)
        ▼
GCP Cloud Run (`ruella-api`, project `ruella-prod`, region `europe-west1`)
  • scale-to-zero (`min-instances=0`, `max-instances=1`), 512Mi RAM, 1 vCPU
  • Go API server + public landing page at / with static assets under /_l/
  • Authenticated Flutter web app at /app/ + /login and protected /admin
  • Public legal pages served directly at `/privacy`, `/terms`, `/delete-account` (`site/`)
  • Firebase Auth (`AUTH_MODE=firebase`, `FIREBASE_PROJECT_ID=ruella-prod`)
  • Vertex AI Gemini (`VERTEX_PROJECT=ruella-prod`, `VERTEX_LOCATION=global`)
        │
        ▼ GCS FUSE mount at /app/gcs
Private GCS Bucket (`gs://ruella-media-prod`)
  • `gardrop.db` (SQLite)
  • `uploads/` (`users/<uid>/...` + legacy flat files)

www.ruella.app / ruella-prod.web.app / ruella-prod.firebaseapp.com
        │ Firebase Hosting (`ruella-prod`, zero static files)
        ▼ 301 redirect (`^/(?P<path>.*)$` → `https://ruella.app/:path`)
https://ruella.app/  (preserves Firebase Auth `/__/auth/*` reserved paths)
```

## Key Identifiers (`ruella-prod`)

| Resource | Value |
| --- | --- |
| GCP / Firebase Project | `ruella-prod` (`48930937076`) |
| Region | `europe-west1` |
| Cloud Run Service | `ruella-api` (`https://ruella.app`, `https://api.ruella.app`) |
| Runtime Service Account | `ruella-sa@ruella-prod.iam.gserviceaccount.com` |
| Media & DB Bucket | `gs://ruella-media-prod` (private, `public_access_prevention: enforced`) |
| Artifact Registry | `europe-west1-docker.pkg.dev/ruella-prod/ruella` |
| Redirect-Only Hosting | `ruella-prod` (`www.ruella.app`, `ruella-prod.web.app`, `ruella-prod.firebaseapp.com` → 301 `https://ruella.app/:path`) |
| Cloudflare Zone (`ruella.app`) | `259626706ac959ebbd92b3b044dd7c69` |
| Pub/Sub RTDN Push | `projects/ruella-prod/subscriptions/ruella-play-rtdn-push` |
| Billing Sync Cron | Cloud Scheduler `ruella-billing-sync` (`europe-west1`, `0 4 * * *` UTC) |

## DNS Records (`ruella.app` on Cloudflare)

All records pointing to Google Cloud Run and Firebase Hosting must remain **`proxied: false` (DNS-only)** so Google-managed TLS certificates provision and renew cleanly:

| Type | Name | Content | Proxy | Purpose |
| --- | --- | --- | --- | --- |
| `A` | `ruella.app` | `216.239.32.21`, `34.21`, `36.21`, `38.21` | DNS-only | Cloud Run (`ruella-api` web app, API & legal pages) |
| `AAAA` | `ruella.app` | `2001:4860:4802:32::15` .. `38::15` | DNS-only | Cloud Run IPv6 |
| `CNAME` | `api.ruella.app` | `ghs.googlehosted.com` | DNS-only | Cloud Run (`ruella-api` API alias) |
| `CNAME` | `www.ruella.app` | `ruella-prod.web.app` | DNS-only | 301 redirect → `https://ruella.app/` |
| `TXT` | `ruella.app` | `google-site-verification=...` | DNS-only | Google Site Verification / Cloud Run mapping & Workspace |
| `MX` | `ruella.app` | `smtp.google.com` | DNS-only | Google Workspace email |
| `TXT` | `ruella.app` | `v=spf1 include:_spf.google.com ~all` | DNS-only | Google Workspace SPF |
| `TXT` | `google._domainkey.ruella.app` | *(DKIM key)* | DNS-only | Google Workspace DKIM |

## Common Operations

### Deploy Landing Page + Backend + Flutter Web + Legal Pages (`ruella-api`)

> **Important:** Do **not** run `make deploy` if it would overwrite live billing/secret env vars (`BILLING_ENFORCEMENT=on`, `PLAY_SERVICE_ACCOUNT_JSON_B64`, `APPLE_IAP_PRIVATE_KEY_B64`, etc.). Update the image directly:

```bash
IMG="europe-west1-docker.pkg.dev/ruella-prod/ruella/server:atelier-$(date -u +%Y%m%d%H%M%S)"
docker build -f Dockerfile.cloudrun -t "$IMG" . && docker push "$IMG"
gcloud run services update ruella-api --project=ruella-prod --region=europe-west1 --image="$IMG"
```

The image sets `LANDING_DIR=/app/landing` and includes the Node build, Flutter build and legal pages. Verify anonymous access to `/`, `/atelier`, `/download`, `/privacy`, `/terms` and `/delete-account`. Check that `/app/` opens login in a fresh browser and that the API health endpoint returns 200. Confirm the new revision serves all traffic.

### Legacy Decommission Note

The legacy `gardrop` service, `gardrop.dyttabak.com` domain mapping/DNS, secret `gardrop-auth-creds`, Artifact Registry repo `gardrop`, bucket `gs://gardrop-data-prod`, and service account `gardrop-sa` in `tabak-d8490` were decommissioned on 2026-12-30 after migrating all data to `ruella-prod` and saving a local safety backup under `~/.local/share/ruella-backup/gardrop-data-prod/`. The temporary `ruella-site` Firebase Hosting site was removed on 2026-12-30 when `ruella.app` moved directly onto Cloud Run `ruella-api`.
