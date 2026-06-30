# ============================================================
# VisaEligibility Blog — Coolify Deployment Guide
# ============================================================
# For the human operator. This is a step-by-step runbook.
# DO NOT run infra commands yourself — Gilbert executes them.
#
# Estimated time: 20–30 minutes.
#
# Prerequisites:
#   - AppLabX WordPress Base image published to GHCR
#     (see: https://github.com/applabx/wordpress-base)
#   - Coolify v4.1.1 running on Hetzner (178.105.157.205)
#   - Domain visapermit.xyz pointed to 178.105.157.205
# ============================================================

## Overview

This guide deploys `visaeligibility-blog` as a managed Coolify
application with:

- WordPress (from AppLabX base image)
- MariaDB 11 (persistent)
- Redis 7 (object cache)
- Persistent `wp-content` volume

---

## Phase 1 — Git Repository

### 1.1 Verify the repository exists

Open: https://github.com/applabx/visaeligibility-blog

If it doesn't exist, create it:

1. Go to https://github.com/new
2. Owner: **applabx**
3. Name: **visaeligibility-blog**
4. Description: `WordPress site for VisaEligibility Blog. Built on AppLabX WordPress Base.`
5. Visibility: **Public**
6. Do NOT initialize with README
7. Click **Create repository**
8. Then push the local repo:

```bash
cd "/Users/gilbertneo/Desktop/My Apps/applabx/visaeligibility-blog"
git remote add origin https://github.com/applabx/visaeligibility-blog.git
git branch -M main
git push -u origin main --tags
```

---

## Phase 2 — Coolify Setup

### 2.1 Create a new application

1. Open **Coolify** → https://coolify.applabx.com/
2. Click **+ Create New Resource**
3. Choose **Application**
4. Git Repository: `https://github.com/applabx/visaeligibility-blog`
5. Branch: `main`
6. Build Pack: **Dockerfile** (Coolify auto-detects Dockerfile)
7. Click **Save**

### 2.2 Configure persistent storage

> ⚠️ **Critical**: Without this, every redeploy WIPES all uploads,
> plugin configurations, and theme settings.

1. In your application → **Resources** tab
2. Click **Storage** → **Add Persistent Storage**
3. Fill in:
   - **Name**: `visaeligibility-wordpress-data`
   - **Mount Path**: `/var/www/html`
   - **Type**: `Directory`
4. Save

### 2.3 Configure environment variables

Go to **Environment** → **Variables**, add these key-value pairs:

| Key | Value | Notes |
|-----|-------|-------|
| `WORDPRESS_DB_HOST` | `mysql` | Internal Docker network name |
| `WORDPRESS_DB_NAME` | `visaeligibility` | Database name |
| `WORDPRESS_DB_USER` | `wordpress` | DB user |
| `WORDPRESS_DB_PASSWORD` | `<generate-strong-password>` | See 2.4 |
| `WORDPRESS_TABLE_PREFIX` | `wp_` | Keep or change for security |
| `WP_SITE_URL` | `https://visapermit.xyz` | Public URL |
| `PHP_MEMORY_LIMIT` | `512M` | |
| `PHP_UPLOAD_MAX_FILESIZE` | `256M` | |
| `PHP_POST_MAX_SIZE` | `256M` | |
| `WORDPRESS_DEBUG` | `0` | Must be 0 in production |
| `WP_REDIS_HOST` | `redis` | Internal Docker network name |
| `WP_REDIS_PORT` | `6379` | |

### 2.4 Generate strong passwords

Run this locally to generate two strong passwords:

```bash
openssl rand -hex 32
# Use this output for WORDPRESS_DB_PASSWORD

openssl rand -hex 32
# Use this output for MARIADB_ROOT_PASSWORD (in Coolify DB config below)
```

### 2.5 Add MariaDB resource

1. In **Resources** → **+ Add Resource** → **Database**
2. Choose: **MariaDB 11**
3. Name: `visaeligibility-mysql`
4. Version: `11`
5. In **Environment Variables**, set:
   - `MARIADB_DATABASE`: `visaeligibility`
   - `MARIADB_USER`: `wordpress`
   - `MARIADB_PASSWORD`: `<same password as WORDPRESS_DB_PASSWORD>`
   - `MARIADB_ROOT_PASSWORD`: `<second password from 2.4>`
6. Persistent storage: add `/var/lib/mysql` → `visaeligibility-mysql-data`
7. Click **Save**

### 2.6 Add Redis resource

1. In **Resources** → **+ Add Resource** → **Database**
2. Choose: **Redis** (latest stable, 7.x)
3. Name: `visaeligibility-redis`
4. No persistent storage needed (data is disposable)
5. Click **Save**

---

## Phase 3 — Domain & SSL

### 3.1 Configure DNS

1. Go to your DNS provider (Cloudflare or wherever visapermit.xyz is managed)
2. Add / update the A record:
   - **Name**: `visapermit.xyz` (or `@` for apex)
   - **Value**: `178.105.157.205`
   - **Proxy**: **DNS Only** (grey cloud) until SSL is issued
3. Wait 5 minutes for DNS propagation

### 3.2 Enable SSL in Coolify

1. In your Coolify application → **Domains** tab
2. Add domain: `visapermit.xyz`
3. Enable **Let's Encrypt** (automatic SSL)
4. Save — Coolify will request a certificate
5. Once issued, switch DNS proxy to **Proxied** (orange cloud)

---

## Phase 4 — Deploy

### 4.1 Deploy the application

1. In **Deployments** tab, click **Deploy**
2. Watch the logs for:
   - `FROM ghcr.io/applabx/wordpress-base:v1.0.0` — pulls base image
   - WordPress plugins installing
   - Apache starting
3. Wait for **healthy** status (up to 3 minutes on first deploy)

### 4.2 Run WordPress setup (first-time only)

If this is a fresh install (no existing data):

1. Open https://visapermit.xyz/wp-admin/install.php
2. Follow the WordPress setup wizard:
   - Site Title: **VisaEligibility Blog**
   - Username / password: create your admin account
   - Email: your admin email
3. Log in and:
   - Install **Redis Object Cache** plugin
   - Activate it → Settings → Enable Object Cache
   - Install your other required plugins

### 4.3 Restore from backup (if migrating)

If migrating from an existing site:

```bash
# Upload your backup archive to the server
scp backup-YYYYMMDD-HHMMSS.tar.gz root@178.105.157.205:/opt/

# SSH into the server
ssh root@178.105.157.205

cd /opt/visaeligibility-blog
./scripts/restore.sh /opt/backup-YYYYMMDD-HHMMSS.tar.gz
```

---

## Phase 5 — Post-Deploy Verification

Run through this checklist:

- [ ] Site loads at https://visapermit.xyz
- [ ] HTTPS shows green lock (Let's Encrypt active)
- [ ] WordPress admin at https://visapermit.xyz/wp-admin works
- [ ] Upload a test image in Media Library
- [ ] Redis object cache is connected (Redis Object Cache plugin → status)
- [ ] `wp-content` survives a redeploy (persistent storage confirmed)
- [ ] Healthcheck endpoint returns 200: https://visapermit.xyz/healthz
- [ ] Wordfence plugin active and running
- [ ] Yoast SEO plugin configured

---

## Common Issues

### Issue: "No validated & reachable servers" UI error

This is a known Coolify v4.1.1 bug. Refresh the page or
log out and back in. The server is likely fine.

### Issue: Build fails with "ghcr.io access denied"

1. Go to https://github.com/applabx/wordpress-base → Packages
2. Set the package to **Public**, or create a GitHub PAT with
   `read:packages` scope and add it to Coolify as a secret.

### Issue: Database connection error after first deploy

WordPress needs ~30s after MariaDB starts. Wait and retry.
If persistent, check `WORDPRESS_DB_PASSWORD` matches
`MARIADB_PASSWORD` in the MariaDB resource config.

### Issue: SSL certificate not issuing

1. Confirm DNS is pointing to 178.105.157.205:
   `dig A visapermit.xyz +short`
2. Ensure DNS is set to DNS-only (grey cloud)
3. In Coolify → Domains, delete and re-add the domain
4. Wait 2 minutes, then retry

---

## Maintenance

### Daily / Weekly Backups

Set up a cron job on the Coolify server:

```bash
# SSH to server
ssh root@178.105.157.205

# Create backup directory
mkdir -p /opt/visaeligibility-blog/backups

# Copy backup script
# (upload scripts/backup.sh from this repo)

# Test backup
chmod +x /opt/visaeligibility-blog/scripts/backup.sh
/opt/visaeligibility-blog/scripts/backup.sh

# Add to crontab (runs daily at 2 AM)
crontab -e
# Add: 0 2 * * * /opt/visaeligibility-blog/scripts/backup.sh >> /var/log/visaeligibility-backup.log 2>&1
```

### Updating plugins

Do NOT update plugins directly in the WordPress admin on a
container-managed deployment — they will be LOST on next deploy.

Instead:

1. Add plugin update to `Dockerfile`
2. Commit and push to GitHub
3. Redeploy in Coolify

Or: mount `wp-content` from a persistent volume (already done
in Phase 2.2) and update directly — those changes persist across
redeploys.
