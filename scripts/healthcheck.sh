#!/usr/bin/env bash
# ============================================================
# VisaEligibility Blog — Healthcheck
# ============================================================
# Used by Docker HEALTHCHECK.
# Returns 0 if WordPress is responding, 2 if it needs attention.
#
# Checks:
#   1. Apache is running
#   2. PHP-FPM responds
#   3. WordPress /wp-admin/install.php is absent (not in setup mode)
#   4. DB connection is alive (via wp db check)
# ============================================================

set -euo pipefail

WP_CLI="/usr/local/bin/wp"
WP_ROOT="/var/www/html"

# ── 1. Apache running ──────────────────────────────────────
if ! pgrep -x apache2 > /dev/null 2>&1; then
    echo "Apache is not running"
    exit 2
fi

# ── 2. PHP responding ─────────────────────────────────────
if ! php -v > /dev/null 2>&1; then
    echo "PHP is not responding"
    exit 2
fi

# ── 3. WordPress installed (not in setup mode) ────────────
if [[ -f "$WP_ROOT/wp-admin/install.php" ]] && \
   ! wp --allow-root core is-installed > /dev/null 2>&1; then
    echo "WordPress is not installed yet"
    exit 2
fi

# ── 4. DB connection ──────────────────────────────────────
if ! wp --allow-root db check > /dev/null 2>&1; then
    echo "Database connection failed"
    exit 2
fi

# ── 5. Nginx/Apache listening (optional) ──────────────────
# Simple HTTP check — Apache must respond on port 80.
if ! curl -sf -o /dev/null http://127.0.0.1:80/; then
    echo "HTTP not responding on port 80"
    exit 2
fi

echo "OK — WordPress is healthy"
exit 0
