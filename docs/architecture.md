# VisaEligibility Blog — Architecture

## System Overview

```
┌─────────────────────────────────────────────────────────────┐
│                        Coolify                               │
│  ┌─────────────┐   ┌──────────────┐   ┌────────────────┐  │
│  │  WordPress  │◄──│   MariaDB 11  │   │    Redis 7    │  │
│  │  (Apache)   │   │  (persistent) │   │  (object cache)│  │
│  └──────┬──────┘   └──────────────┘   └────────────────┘  │
│         │                                                      │
│         ▼                                                      │
│  Persistent Volume: /var/www/html (wp-content, plugins,       │
│                      themes, uploads)                          │
└─────────────────────────────────────────────────────────────┘
              │
              ▼
        ┌─────────────────┐
        │   Cloudflare   │  DNS, CDN, SSL (flexible or full)
        │   visapermit.xyz │  Proxy, WAF
        └────────┬────────┘
                 │
                 ▼
           Public Internet
```

## Container Images

| Image | Source | Role |
|-------|--------|------|
| `applabx/wordpress-base` | GHCR (base) | PHP 8.3, Apache 2.4, WP-CLI, hardening |
| `visaeligibility-blog` | Built from `Dockerfile` | Base + site plugins |

## Data Persistence

| Data | Storage | Survives Redeploy? |
|------|---------|-------------------|
| WordPress core + plugins + themes | Persistent volume `/var/www/html` | ✅ Yes |
| Uploads (`wp-content/uploads`) | Persistent volume `/var/www/html` | ✅ Yes |
| Database (MariaDB) | Persistent volume `/var/lib/mysql` | ✅ Yes |
| Redis cache | Ephemeral (disposable) | ❌ No (by design) |
| OPcache | In-memory | ❌ No (by design) |

## WordPress Plugin Stack

Pre-installed at build time via `Dockerfile`:

| Plugin | Purpose |
|--------|---------|
| Wordfence | Security, firewall, malware scanning |
| All-In-One WP Security | Additional hardening, login protection |
| Yoast SEO | On-page SEO, XML sitemaps |
| Redis Object Cache | Object cache (requires Redis service) |

## Environment Variables

### WordPress (Container)

| Variable | Default | Purpose |
|----------|---------|---------|
| `WORDPRESS_DB_HOST` | `mysql` | MariaDB hostname on Docker network |
| `WORDPRESS_DB_NAME` | `visaeligibility` | Database name |
| `WORDPRESS_DB_USER` | `wordpress` | DB user |
| `WORDPRESS_DB_PASSWORD` | — | DB password (secret) |
| `WORDPRESS_TABLE_PREFIX` | `wp_` | Table prefix |
| `WP_SITE_URL` | — | Public site URL |
| `WORDPRESS_DEBUG` | `0` | Debug mode |
| `WP_REDIS_HOST` | `redis` | Redis hostname |
| `WP_REDIS_PORT` | `6379` | Redis port |
| `PHP_MEMORY_LIMIT` | `512M` | PHP memory limit |
| `PHP_UPLOAD_MAX_FILESIZE` | `256M` | Max upload size |

### MariaDB

| Variable | Purpose |
|----------|---------|
| `MARIADB_DATABASE` | Database name (matches `WORDPRESS_DB_NAME`) |
| `MARIADB_USER` | DB user (matches `WORDPRESS_DB_USER`) |
| `MARIADB_PASSWORD` | DB password (matches `WORDPRESS_DB_PASSWORD`) |
| `MARIADB_ROOT_PASSWORD` | Root password (separate from app user) |

## Network

- Internal Docker bridge: `visaeligibility-net`
- Exposed port: `8080:80` (local compose)
- Production: Coolify handles port mapping

## Backup Strategy

See `scripts/backup.sh` for the implementation.

- **Frequency**: Daily at 02:00 (cron)
- **Retention**: 7 daily + 4 weekly
- **Backup items**: `wp-content/` (tar.gz) + MariaDB dump (gzip)
- **Storage**: `/opt/visaeligibility-blog/backups/` on the server

## Deployment Flow

```
GitHub Push
    │
    ▼
Coolify detects new commit
    │
    ▼
Pull latest base image (ghcr.io/applabx/wordpress-base:v1.0.0)
    │
    ▼
Build visaeligibility-blog image (install plugins)
    │
    ▼
Stop existing container
    │
    ▼
Start new container (persistent volumes preserved)
    │
    ▼
Healthcheck passes → Deployment successful
```

## Key Design Decisions

1. **Base image pattern**: All PHP/Apache hardening lives in the base image.
   The downstream `Dockerfile` only adds plugins. This means all sites
   get security patches automatically when base image is updated.

2. **Persistent `/var/www/html`**: WordPress state (uploads, plugin configs,
   themes) survives redeploys. Without this volume, every deploy wipes the site.

3. **Redis ephemeral**: Object cache is intentionally disposable. It speeds up
   repeated queries but losing it has no data consequence.

4. **Debian Trixie Apache**: The base image uses `php:8.3-apache` which is
   Debian Trixie (testing). This is fine for containers but means the host
   server should be Debian Trixie or similar. Hetzner Debian 12 (Bookworm)
   is stable enough to run Docker containers running Trixie.

5. **msmtp over Postfix**: Lightweight send-only SMTP. No mail queue,
   no daemon overhead. Mail sent via `wp_mail()` or CLI.
