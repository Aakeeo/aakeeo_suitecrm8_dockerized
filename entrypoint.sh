#!/bin/bash
set -e

# ── Defaults ───────────────────────────────────────────────
: "${SUITECRM_ADMIN_USER:=admin}"
: "${SUITECRM_ADMIN_PASSWORD:=admin}"
: "${SUITECRM_DEMO_DATA:=false}"
: "${DB_HOST:=db}"
: "${DB_NAME:=suitecrm}"
: "${DB_USER:=suitecrm}"
: "${DB_PASSWORD:=suitecrm}"
: "${SUITECRM_SITE_URL:=http://localhost:8080}"

# Translate Docker-convention true/false → SuiteCRM CLI yes/no
if [ "${SUITECRM_DEMO_DATA}" = "true" ]; then
    DEMO_DATA="yes"
else
    DEMO_DATA="no"
fi

INSTALL_MARKER="/var/www/html/public/legacy/config.php"

# ── Progress display ──────────────────────────────────────
TOTAL_STEPS=6

progress() {
    local step="$1"
    local total="$2"
    local message="$3"
    local bar_width=10
    local filled=$(( step * bar_width / total ))
    local empty=$(( bar_width - filled ))
    local pct=$(( step * 100 / total ))
    local bar=""

    for ((i = 0; i < filled; i++)); do bar+="█"; done
    for ((i = 0; i < empty; i++)); do bar+="░"; done

    printf "[%d/%d] %s %3d%%  %s\n" "$step" "$total" "$bar" "$pct" "$message"
}

# ── First-boot installation ───────────────────────────────
if [ ! -f "${INSTALL_MARKER}" ]; then
    echo ""
    echo "============================================"
    echo "  Aakeeo SuiteCRM 8 — First-boot installer"
    echo "============================================"
    echo ""

    # Step 1: Wait for MariaDB
    progress 1 $TOTAL_STEPS "Waiting for database..."
    MAX_ATTEMPTS=60
    ATTEMPT=0
    until php -r "new mysqli('${DB_HOST}', '${DB_USER}', '${DB_PASSWORD}', '${DB_NAME}');" 2>/dev/null; do
        ATTEMPT=$((ATTEMPT + 1))
        if [ "${ATTEMPT}" -ge "${MAX_ATTEMPTS}" ]; then
            progress 1 $TOTAL_STEPS "ERROR: Database not reachable after ${MAX_ATTEMPTS} attempts. Aborting."
            exit 1
        fi
        progress 1 $TOTAL_STEPS "Attempt ${ATTEMPT}/${MAX_ATTEMPTS} — retrying in 3s..."
        sleep 3
    done
    progress 1 $TOTAL_STEPS "Database is ready."

    # Step 2: Run SuiteCRM installer
    # NOTE: the suitecrm:app:install CLI uses -U/-P for DB creds and -u/-p for site/admin creds.
    progress 2 $TOTAL_STEPS "Installing SuiteCRM (this takes a few minutes)..."
    php bin/console suitecrm:app:install \
        -U "${DB_USER}" \
        -P "${DB_PASSWORD}" \
        -H "${DB_HOST}" \
        -N "${DB_NAME}" \
        -u "${SUITECRM_ADMIN_USER}" \
        -p "${SUITECRM_ADMIN_PASSWORD}" \
        -S "${SUITECRM_SITE_URL}" \
        -d "${DEMO_DATA}" \
        --no-interaction

    # Step 3: Verify installation
    progress 3 $TOTAL_STEPS "Verifying installation..."
    if [ ! -f "${INSTALL_MARKER}" ]; then
        progress 3 $TOTAL_STEPS "ERROR: Installation failed — ${INSTALL_MARKER} was not created."
        exit 1
    fi

    # Step 4: Fix file ownership and permissions
    progress 4 $TOTAL_STEPS "Setting file permissions..."
    chown -R www-data:www-data /var/www/html
    find /var/www/html -type d -exec chmod 2755 {} \;
    find /var/www/html -type f -exec chmod 0644 {} \;
    chmod +x /var/www/html/bin/console

    # Step 5: Start cron
    progress 5 $TOTAL_STEPS "Starting cron scheduler..."
    service cron start

    # Step 6: Hand off to Apache
    progress 6 $TOTAL_STEPS "Starting Apache..."
    echo ""
    echo "============================================"
    echo "  Installation complete!"
    echo "  URL:   ${SUITECRM_SITE_URL}"
    echo "  Admin: ${SUITECRM_ADMIN_USER}"
    echo "============================================"
    echo ""

    exec "$@"
else
    echo "SuiteCRM already installed — skipping installer."

    # ── Start cron (for SuiteCRM schedulers) ──────────────
    service cron start

    # ── Hand off to Apache ────────────────────────────────
    exec "$@"
fi
