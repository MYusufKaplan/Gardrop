# Gardrop — GCP Cloud Run Infrastructure

## Architecture

```
Cloudflare DNS (gardrop.dyttabak.com)
        │ CNAME → ghs.googlehosted.com
        ▼
GCP Cloud Run (gardrop, europe-west1)
  • scale-to-zero, max 1 instance
  • 256Mi RAM, 1 vCPU (throttled when idle)
  • Go server + Flutter web (single container)
        │
        ▼ GCS FUSE mount at /app/gcs
GCS Bucket (gardrop-data-prod)
  • gardrop.db (SQLite)
  • uploads/ (clothing images)
```

## One-Time Setup Commands

All commands use project `tabak-d8490`, region `europe-west1`.

### 1. Enable APIs

```bash
gcloud services enable \
  run.googleapis.com \
  artifactregistry.googleapis.com \
  secretmanager.googleapis.com \
  storage.googleapis.com \
  --project=tabak-d8490
```

### 2. Create Artifact Registry repo

```bash
gcloud artifacts repositories create gardrop \
  --repository-format=docker \
  --location=europe-west1 \
  --project=tabak-d8490
```

### 3. Create GCS bucket (data persistence)

```bash
gcloud storage buckets create gs://gardrop-data-prod \
  --location=europe-west1 \
  --project=tabak-d8490 \
  --uniform-bucket-level-access
```

### 4. Create service account

```bash
gcloud iam service-accounts create gardrop-sa \
  --display-name="Gardrop Cloud Run" \
  --project=tabak-d8490
```

Grant GCS access (for FUSE mount):

```bash
gcloud storage buckets add-iam-policy-binding gs://gardrop-data-prod \
  --member="serviceAccount:gardrop-sa@tabak-d8490.iam.gserviceaccount.com" \
  --role="roles/storage.objectAdmin"
```

Grant Secret Manager access:

```bash
gcloud projects add-iam-policy-binding tabak-d8490 \
  --member="serviceAccount:gardrop-sa@tabak-d8490.iam.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"
```

### 5. Create secrets (auth credentials)

```bash
echo -n "USERNAME_HERE" | gcloud secrets create gardrop-auth-user \
  --data-file=- --project=tabak-d8490

echo -n "PASSWORD_HERE" | gcloud secrets create gardrop-auth-pass \
  --data-file=- --project=tabak-d8490
```

### 6. Configure Docker auth for Artifact Registry

```bash
gcloud auth configure-docker europe-west1-docker.pkg.dev
```

### 7. Deploy (first time and subsequent)

```bash
make deploy
```

### 8. Map custom domain

```bash
gcloud beta run domain-mappings create \
  --service=gardrop \
  --domain=gardrop.dyttabak.com \
  --region=europe-west1 \
  --project=tabak-d8490
```

### 9. Cloudflare DNS record

Add a CNAME via Cloudflare dashboard or API:

```bash
curl -X POST "https://api.cloudflare.com/client/v4/zones/54cdcb63c1f3d2a1dc22a0ef2e006122/dns_records" \
  -H "Authorization: Bearer YOUR_CF_TOKEN" \
  -H "Content-Type: application/json" \
  --data '{
    "type": "CNAME",
    "name": "gardrop",
    "content": "ghs.googlehosted.com",
    "proxied": false,
    "ttl": 1
  }'
```

> ⚠️ Must be `proxied: false` (DNS-only) for Cloud Run domain mapping TLS to work.

## Costs

| Resource | Monthly Cost |
|----------|-------------|
| Cloud Run (scale-to-zero) | ~$0 idle |
| GCS (few MB) | ~$0.01 |
| Artifact Registry | ~$0.10 |
| Secrets (2) | free tier |
| **Total** | **< $0.50/month** |

## Updating Auth Credentials

```bash
echo -n "NEW_VALUE" | gcloud secrets versions add gardrop-auth-user --data-file=- --project=tabak-d8490
echo -n "NEW_VALUE" | gcloud secrets versions add gardrop-auth-pass --data-file=- --project=tabak-d8490
```

Then redeploy: `make deploy`

## Flutter Web Auth

The Flutter app connects to the same origin (no separate API URL needed).
The browser's native basic auth dialog will prompt for credentials on first visit.
Credentials are cached for the session.
