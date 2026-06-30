#!/usr/bin/env bash
# ============================================================
# VisaEligibility Blog — Restore Script
# ============================================================
# Restores a full backup (created by backup.sh).
#
# Usage:
#   ./restore.sh /path/to/backup-YYYYMMDD-HHMMSS.tar.gz
#
# What it does:
#   1. Extracts the archive
#   2. Restores wp-content files
#   3. Restores MariaDB database
#   4. Clears WordPress object cache
#
# WARNING: This overwrites the current site data.
#   Always test on a staging environment first.
# ============================================================

set -euo pipefail
IFS=$'\n\t'

# ── Config ────────────────────────────────────────────────
BACKUP_FILE="${1:-}"

if [[ -z "$BACKUP_FILE" ]]; then
    echo "Usage: $0 <backup-archive.tar.gz>"
    echo "Example: $0 /opt/visaeligibility-blog/backups/backup-20250101-020000.tar.gz"
    exit 1
fi

if [[ ! -f "$BACKUP_FILE" ]]; then
    echo "Error: File not found: $BACKUP_FILE"
    exit 1
fi

DB_HOST="${DB_HOST:-mysql}"
DB_NAME="${WORDPRESS_DB_NAME:-visaeligibility}"
DB_USER="${BACKUP_USER:-root}"
DB_PASS="${MARIADB_ROOT_PASSWORD:-}"
WP_CONTAINER="${WP_CONTAINER:-visaeligibility-blog}"
RESTORE_TMP="$(mktemp -d)"
trap "rm -rf $RESTORE_TMP" EXIT

# ── Helpers ───────────────────────────────────────────────
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

# ── Extract ───────────────────────────────────────────────
log "Extracting $BACKUP_FILE..."
tar -xzf "$BACKUP_FILE" -C "$RESTORE_TMP"
EXTRACTED_DIR=$(find "$RESTORE_TMP" -mindepth 1 -maxdepth 1 -type d | head -1)

if [[ -z "$EXTRACTED_DIR" ]]; then
    echo "Error: Could not find extracted backup directory"
    exit 1
fi

# ── 1. Restore WordPress files ────────────────────────────
WP_CONTENT_ARCHIVE="$EXTRACTED_DIR/wp-content.tar.gz"
if [[ -f "$WP_CONTENT_ARCHIVE" ]]; then
    log "Restoring wp-content..."
    # Copy instead of extract directly to avoid corrupting active files
    docker exec "$WP_CONTAINER" sh -c \
        "cp -r /var/www/html/wp-content /var/www/html/wp-content.bak-$(date +%s)" \
        || true
    docker exec "$WP_CONTAINER" sh -c \
        "rm -rf /var/www/html/wp-content/*" \
        || true
    docker exec "$WP_CONTAINER" sh -c \
        "tar xzf - -C /var/www/html < /dev/stdin" \
        < "$WP_CONTENT_ARCHIVE"
    log "  ✓ wp-content restored"
else
    log "  ⚠ No wp-content archive found — skipping file restore"
fi

# ── 2. Restore database ────────────────────────────────────
DB_ARCHIVE="$EXTRACTED_DIR/database.sql.gz"
if [[ -f "$DB_ARCHIVE" ]]; then
    log "Restoring database..."
    gunzip < "$DB_ARCHIVE" | mysql \
        -h"$DB_HOST" \
        -u"$DB_USER" \
        -p"$DB_PASS" \
        "$DB_NAME"
    log "  ✓ database restored"
else
    log "  ⚠ No database archive found — skipping DB restore"
fi

# ── 3. Clear caches ───────────────────────────────────────
log "Clearing WordPress caches..."
docker exec "$WP_CONTAINER" wp --allow-root cache flush || true
docker exec "$WP_CONTAINER" wp --allow-root transient delete-all || true
log "  ✓ caches cleared"

log "Restore complete."
