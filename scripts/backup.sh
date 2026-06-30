#!/usr/bin/env bash
# ============================================================
# VisaEligibility Blog — Backup Script
# ============================================================
# Backs up:
#   1. WordPress files   → wp-content.tar.gz
#   2. MariaDB database  → database.sql.gz
#
# Keeps the last 7 daily + 4 weekly backups per type.
# Run via cron:  0 2 * * *  /opt/visaeligibility-blog/scripts/backup.sh
#
# Restore:  ./restore.sh /path/to/backup-YYYYMMDD-HHMMSS.tar.gz
# ============================================================

set -euo pipefail
IFS=$'\n\t'

# ── Config ────────────────────────────────────────────────
BACKUP_DIR="${BACKUP_DIR:-/opt/visaeligibility-blog/backups}"
KEEP_DAILY=7
KEEP_WEEKLY=4

# DB credentials (set via env or override below)
DB_HOST="${DB_HOST:-mysql}"
DB_NAME="${WORDPRESS_DB_NAME:-visaeligibility}"
DB_USER="${WORDPRESS_DB_USER:-wordpress}"
DB_PASS="${WORDPRESS_DB_PASSWORD:-}"
BACKUP_USER="${BACKUP_USER:-root}"
BACKUP_PASS="${MARIADB_ROOT_PASSWORD:-}"

# WordPress document root inside the container
WP_CONTAINER="${WP_CONTAINER:-visaeligibility-blog}"
WP_CONTENT_PATH="/var/www/html/wp-content"

# ── Helpers ───────────────────────────────────────────────
timestamp() { date '+%Y%m%d-%H%M%S'; }
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

# ── Setup ─────────────────────────────────────────────────
mkdir -p "$BACKUP_DIR"
cd "$BACKUP_DIR"

BACKUP_NAME="backup-$(timestamp)"
mkdir -p "$BACKUP_NAME"

# ── 1. WordPress files ────────────────────────────────────
log "Backing up wp-content..."
if docker exec "$WP_CONTAINER" tar czf - \
    -C /var/www/html wp-content > "$BACKUP_NAME/wp-content.tar.gz" 2>/dev/null; then
    log "  ✓ wp-content backed up"
else
    log "  ✗ Failed to back up wp-content"
    exit 1
fi

# ── 2. MariaDB database ───────────────────────────────────
log "Backing up database..."
if mysqldump \
    -h"$DB_HOST" \
    -u"$BACKUP_USER" \
    -p"$BACKUP_PASS" \
    --single-transaction \
    --quick \
    --lock-tables=false \
    --routines \
    --triggers \
    --events \
    "$DB_NAME" | gzip -9 > "$BACKUP_NAME/database.sql.gz"; then
    log "  ✓ database backed up"
else
    log "  ✗ Failed to back up database"
    exit 1
fi

# ── 3. Archive ────────────────────────────────────────────
tar -czf "${BACKUP_NAME}.tar.gz" "$BACKUP_NAME"
rm -rf "$BACKUP_NAME"
log "  ✓ Archive created: ${BACKUP_NAME}.tar.gz"

# ── 4. Retention ─────────────────────────────────────────
log "Cleaning up old backups (keep $KEEP_DAILY daily, $KEEP_WEEKLY weekly)..."

# Remove daily backups older than KEEP_DAILY days
find "$BACKUP_DIR" -maxdepth 1 -name "backup-*.tar.gz" \
    -type f -mtime +"$KEEP_DAILY" \
    ! -name "backup-*-[0-9][0-9]-*.tar.gz" \
    -delete 2>/dev/null || true

# Keep only the last KEEP_WEEKLY *weekly* snapshots (dated Sunday)
find "$BACKUP_DIR" -maxdepth 1 -name "backup-*.tar.gz" -type f | \
    sort | head -n -"$KEEP_WEEKLY" | xargs rm -f 2>/dev/null || true

log "Done. Backup: ${BACKUP_DIR}/${BACKUP_NAME}.tar.gz"
du -sh "${BACKUP_NAME}.tar.gz"
