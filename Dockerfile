# ============================================================
# VisaEligibility Blog — Dockerfile
# ============================================================
# Inherits from the AppLabX WordPress Base image.
# All PHP, Apache, OPcache, and hardening is pre-configured there.
#
# This Dockerfile only adds site-specific customisation:
#   - WordPress plugins (installed at build time)
#   - Custom theme / wp-content
#   - Site-specific configuration
#
# The base image already includes:
#   PHP 8.3, Apache 2.4, WP-CLI 2.11.0, imagick, redis,
#   opcache, jpegoptim, optipng, webp, msmtp, mariadb-client
# ============================================================

FROM ghcr.io/applabx/wordpress-base:v1.0.0

# ── Build arguments ────────────────────────────────────────
# Use --build-arg WP_SITE_URL=https://visapermit.xyz
# to set the site URL at build time.
ARG WP_SITE_URL=${WP_SITE_URL:-https://visapermit.xyz}

# ── Labels ─────────────────────────────────────────────────
LABEL maintainer="AppLabX <dev@applabx.com>" \
      org.opencontainers.image.title="VisaEligibility Blog" \
      org.opencontainers.image.description="WordPress site for VisaEligibility Blog" \
      org.opencontainers.image.source="https://github.com/applabx/visaeligibility-blog"

# ── Install plugins at build time ────────────────────────────
# These are installed during image build so they ship with the
# container. For rapid iteration, prefer docker-compose overrides
# or wp-cli in a deploy hook.
#
# Security / SEO plugins (always):
RUN wp plugin install \
        wordfence \
        all-in-one-wp-security-and-firewall \
        wordpress-seo \
        --allow-root \
    && wp plugin activate \
        wordfence \
        all-in-one-wp-security-and-firewall \
        wordpress-seo \
        --allow-root \
    && wp cache flush --allow-root

# ── Production hardening ────────────────────────────────────
# Disable WordPress file editor (no inline theme editing).
# Uncomment after initial setup is complete.
# RUN wp --allow-root config set DISALLOW_FILE_EDIT true

# ── Copy custom wp-content (optional) ────────────────────
# Uncomment and copy your custom theme/plugins here:
# COPY wp-content/uploads/.htaccess /var/www/html/wp-content/uploads/.htaccess
# COPY wp-content/languages/       /var/www/html/wp-content/languages/

# ── Entrypoint & CMD ──────────────────────────────────────
# Inherited from the base image — no override needed.
# The base image's entrypoint handles DB init, wp-config.php,
# and Apache startup.
