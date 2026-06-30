# VisaEligibility Blog

WordPress site for VisaEligibility Blog content. Built on [AppLabX WordPress Base](https://github.com/applabx/wordpress-base).

## Stack

| Component | Version | Notes |
|-----------|---------|-------|
| PHP | 8.3 | Via `applabx/wordpress-base` |
| Apache | 2.4 | Debian Trixie |
| WordPress | latest | Installed at runtime |
| MariaDB | 11 | Persistent storage required |
| Redis | 7 | Object cache backend |
| WP-CLI | 2.11 | Available as `wp` inside container |

## Quick Start (Local)

```bash
cp .env.example .env
# Edit .env with your values

docker compose up -d
open http://localhost:8080
```

## Production Deployment

See [coolify/deployment.md](coolify/deployment.md) for the full runbook.

**TL;DR**: This is a Coolify-managed deployment. Do not `docker compose up`
on the production server — Coolify owns the container lifecycle.

## Repository Structure

```
.
├── Dockerfile                 # Site-specific image (inherits base)
├── docker-compose.yml         # Local dev reference stack
├── .env.example               # Environment variable template
├── .gitignore
├── scripts/
│   ├── backup.sh              # Full backup (files + DB)
│   ├── restore.sh             # Restore from backup archive
│   └── healthcheck.sh         # Docker HEALTHCHECK
├── coolify/
│   └── deployment.md          # Full Coolify runbook (for operator)
└── docs/
    └── architecture.md         # System architecture docs
```

## Backup & Restore

```bash
# Backup (run on server or via cron)
./scripts/backup.sh

# Restore
./scripts/restore.sh /path/to/backup-YYYYMMDD-HHMMSS.tar.gz
```

Backups are stored in `/opt/visaeligibility-blog/backups/` with 7 daily
+ 4 weekly retention.

## Customising the Image

Edit `Dockerfile` to add plugins, themes, or configuration at build time:

```dockerfile
FROM ghcr.io/applabx/wordpress-base:v1.0.0

# Add more plugins
RUN wp plugin install redis-cache --allow-root && \
    wp plugin activate redis-cache --allow-root
```

## Healthcheck

The container exposes a healthcheck at `/usr/local/bin/healthcheck.sh`.
Docker uses it to determine container health. It verifies:

1. Apache is running
2. PHP responds
3. WordPress is installed (not in setup mode)
4. Database connection is alive
5. HTTP responds on port 80

## Base Image

This project inherits from `ghcr.io/applabx/wordpress-base:v1.0.0`.

The base image includes:
- PHP 8.3 with OPcache, imagick, Redis, msmtp
- Apache 2.4 with Brotli, HTTP/2, ModSecurity
- WP-CLI 2.11
- WordPress hardening (file permissions, wp-config.php best practices)
- Docker entrypoint that auto-initialises database and wp-config.php

See: https://github.com/applabx/wordpress-base
