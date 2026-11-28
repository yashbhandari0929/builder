# Builder ERP — 24/7 Always-Available Remote Cloud Deployment Guide

This document outlines the architecture, deployment options, database persistence, and configuration for running the **Builder** procurement system 24/7 over the public internet, accessible from any mobile data network (4G/5G) or Wi-Fi without requiring a local PC or shared network.

---

## 1. Cloud Architecture Overview

```
                      ┌────────────────────────────────────────┐
                      │   Android Mobile App ("Builder")       │
                      │  (4G/5G Mobile Data / Remote Wi-Fi)    │
                      └──────────────────┬─────────────────────┘
                                         │ HTTPS / WSS
                                         ▼
                      ┌────────────────────────────────────────┐
                      │    FastAPI Production Cloud API        │
                      │  (Cloud Run / Render / Railway / Fly)  │
                      └───────┬────────────────────┬───────────┘
                              │                    │
              ┌───────────────▼──────────┐  ┌──────▼─────────────────────┐
              │  Managed PostgreSQL DB   │  │   Durable Object Storage   │
              │ (Cloud SQL / Supabase /  │  │ (AWS S3 / Cloudflare R2 /  │
              │  Neon / Render Postgres) │  │  Persistent Cloud Volumes) │
              └──────────────────────────┘  └────────────────────────────┘
```

- **API Protocol:** Secure HTTPS with automatic TLS certificates.
- **Real-Time Synchronization:** Persistent WebSockets (`wss://<domain>/api/ws`) with auto-reconnection and event broadcasting to all connected mobile clients.
- **Push Notifications:** Firebase Cloud Messaging (FCM) with device token registration and in-app fallback.
- **Data Durability:** Managed PostgreSQL with SQLAlchemy connection pooling (`pool_pre_ping=True`, `pool_recycle=1800`) and structured JSON backup snapshots.

---

## 2. Deployment Options

### Option A: Render.com (Recommended for instant 1-Click Zero-Maintenance Deployment)
The repository includes a ready-to-deploy `backend/render.yaml` specification:

1. Push the code to a GitHub repository.
2. Log into [Render.com](https://render.com) and click **New > Blueprint**.
3. Select your repository. Render will automatically provision:
   - **`builder-postgres`**: Managed PostgreSQL database with automatic daily backups.
   - **`builder-erp-api`**: FastAPI Web Service with automated HTTPS URL (`https://builder-erp-xxxx.onrender.com`).
4. Set the Web Service plan to **Starter** (ensures the service stays running 24/7 without idle spin-down).

### Option B: Google Cloud Run + Cloud SQL (Enterprise Google Cloud)
The development machine has `gcloud` installed with user `2024.yash.bhandari@ves.ac.in`.

To deploy:
```bash
# 1. Refresh your interactive Google Cloud login in your browser:
gcloud auth login

# 2. Set your active GCP project:
gcloud config set project chaaturmas

# 3. Build and deploy container to Cloud Run (runs 24/7 with custom domain and managed HTTPS):
gcloud run deploy builder-erp \
    --source backend/ \
    --region asia-south1 \
    --allow-unauthenticated \
    --set-env-vars DATABASE_URL="postgresql://user:pass@host:5432/dbname"
```

### Option C: Docker Compose on any VPS (AWS EC2 / DigitalOcean / Linode / Hetzner)
Use the included `backend/docker-compose.yml`:
```bash
cd backend
docker-compose up -d --build
```
This launches both the PostgreSQL 16 container and the FastAPI application with persistent Docker volumes (`postgres_data`, `uploads_data`, `pos_data`, `backups_data`).

---

## 3. Remote Cloud Database Configuration

The backend automatically detects the database from the `DATABASE_URL` environment variable:

```bash
# Managed PostgreSQL format:
DATABASE_URL=postgresql://<username>:<password>@<host>:<port>/<database_name>

# SQLite Local Persistent format (default if DATABASE_URL is not set):
DATABASE_URL=sqlite:///procurement.db
```

### Compatible Managed Cloud Databases:
- **Supabase PostgreSQL** (Free/Pro managed Postgres with instant connection string)
- **Neon Serverless PostgreSQL** (Reliable Postgres with branching)
- **Google Cloud SQL PostgreSQL**
- **AWS RDS PostgreSQL**

---

## 4. Durable Cloud Object Storage (S3 / Cloudflare R2 / Supabase)

To store uploaded photographs, site condition documents, touch-signed quotation PDFs, and delivery challans in durable cloud storage, configure these environment variables in your hosting dashboard:

```bash
STORAGE_TYPE=s3
S3_BUCKET=your-cloud-bucket-name
S3_REGION=ap-south-1
S3_ACCESS_KEY=your_aws_or_r2_access_key
S3_SECRET_KEY=your_aws_or_r2_secret_key
# Optional for Cloudflare R2 / Supabase / MinIO:
S3_ENDPOINT_URL=https://<account-id>.r2.cloudflarestorage.com
```

*Note: If these are not provided, files are stored on the server's persistent disk volume (`uploads/` and `generated_pos/`).*

---

## 5. Firebase Cloud Messaging (Push Notifications)

1. Go to the [Firebase Console](https://console.firebase.google.com/) and create or open your project.
2. Go to **Project Settings > Service accounts > Generate new private key**.
3. Save the downloaded JSON file as `backend/firebase-service-account.json` (or set `FIREBASE_CREDENTIALS_PATH=/path/to/credentials.json`).
4. The backend will automatically detect the credentials on startup and dispatch native Android push notifications whenever requests, quotations, approvals, signatures, or challans are created.
5. If FCM credentials are not provided, the system seamlessly maintains the in-app notification inbox 24/7 without error.

---

## 6. Configuring the Android Mobile App

The Android app supports three convenient ways to connect to the 24/7 remote cloud backend:

1. **In-App Server Switcher (Zero re-compilation needed):**
   - On the Login screen, tap **Configure Backend Host**.
   - Enter your public HTTPS URL (e.g. `https://builder-erp.onrender.com`).
   - Tap **Save & Apply**. The app immediately verifies connectivity and saves it in `SharedPreferences`.

2. **From Settings (When logged in):**
   - Tap **Settings > Backend Server Configuration**.
   - Update the URL and tap **Update Server URL**.

3. **Compile-Time Preset (Hardened Production Build):**
   Build the APK directly pointing to your production domain:
   ```bash
   flutter build apk --release --dart-define=API_BASE_URL=https://your-api-domain.com
   ```

---

## 7. Database Backup & Disaster Recovery

### Automatic Backups via API:
- Endpoint: `POST /api/system/backup` (Admin role required)
- Generates:
  1. Complete structured JSON snapshot (`database_snapshot_<timestamp>.json`) containing all procurement requests, items, quotes, POs, and inspections.
  2. Physical database snapshot if running SQLite.

### Manual PostgreSQL Cloud Backup:
```bash
# Dump cloud database to local SQL file:
pg_dump "postgresql://user:pass@host:5432/dbname" > backup_$(date +%Y%m%d).sql

# Restore to a new cloud database instance:
psql "postgresql://user:pass@new-host:5432/new_dbname" < backup_20261128.sql
```
