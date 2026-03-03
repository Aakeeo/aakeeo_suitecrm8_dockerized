FROM php:8.2-apache-bookworm

LABEL org.opencontainers.image.title="Aakeeo SuiteCRM 8" \
      org.opencontainers.image.description="SuiteCRM 8.7.1 on PHP 8.2 + Apache" \
      org.opencontainers.image.version="8.7.1" \
      org.opencontainers.image.vendor="Aakeeo"

ENV SUITECRM_VERSION=8.7.1

# ── System dependencies ───────────────────────────────────
RUN apt-get update && apt-get install -y --no-install-recommends \
        libfreetype6-dev \
        libjpeg62-turbo-dev \
        libpng-dev \
        libicu-dev \
        libxml2-dev \
        libzip-dev \
        libc-client-dev \
        libkrb5-dev \
        libldap2-dev \
        cron \
        unzip \
    && rm -rf /var/lib/apt/lists/*

# ── PHP extensions ────────────────────────────────────────
RUN docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-configure imap --with-kerberos --with-imap-ssl \
    && docker-php-ext-install -j"$(nproc)" \
        bcmath \
        gd \
        intl \
        mysqli \
        pdo_mysql \
        soap \
        xml \
        zip \
        imap \
        ldap \
        opcache

# ── Apache configuration ─────────────────────────────────
RUN a2enmod rewrite headers

# Custom vhost — DocumentRoot must be /var/www/html/public
RUN { \
    echo '<VirtualHost *:80>'; \
    echo '    DocumentRoot /var/www/html/public'; \
    echo '    <Directory /var/www/html/public>'; \
    echo '        AllowOverride All'; \
    echo '        Require all granted'; \
    echo '    </Directory>'; \
    echo '    ErrorLog ${APACHE_LOG_DIR}/error.log'; \
    echo '    CustomLog ${APACHE_LOG_DIR}/access.log combined'; \
    echo '</VirtualHost>'; \
} > /etc/apache2/sites-available/000-default.conf

# ── PHP production settings ───────────────────────────────
RUN { \
    echo 'memory_limit = 256M'; \
    echo 'upload_max_filesize = 60M'; \
    echo 'post_max_size = 60M'; \
    echo 'max_execution_time = 300'; \
    echo 'max_input_time = 300'; \
    echo 'display_errors = Off'; \
    echo 'log_errors = On'; \
    echo 'opcache.enable = 1'; \
    echo 'opcache.memory_consumption = 128'; \
    echo 'opcache.max_accelerated_files = 10000'; \
    echo 'opcache.validate_timestamps = 0'; \
} > /usr/local/etc/php/conf.d/suitecrm.ini

# ── Download & extract SuiteCRM ──────────────────────────
RUN curl -fSL "https://github.com/salesagility/SuiteCRM-Core/releases/download/v${SUITECRM_VERSION}/SuiteCRM-${SUITECRM_VERSION}.zip" \
        -o /tmp/suitecrm.zip \
    && unzip -q /tmp/suitecrm.zip -d /tmp/suitecrm \
    && cp -a /tmp/suitecrm/. /var/www/html/ \
    && rm -rf /tmp/suitecrm /tmp/suitecrm.zip

# ── Permissions ───────────────────────────────────────────
RUN chown -R www-data:www-data /var/www/html \
    && find /var/www/html -type d -exec chmod 2755 {} \; \
    && find /var/www/html -type f -exec chmod 0644 {} \; \
    && chmod +x /var/www/html/bin/console

# ── Cron job for SuiteCRM schedulers ─────────────────────
RUN echo '* * * * * www-data cd /var/www/html && php bin/console suitecrm:app:schedulers:run >> /var/log/suitecrm-cron.log 2>&1' \
        > /etc/cron.d/suitecrm \
    && chmod 0644 /etc/cron.d/suitecrm \
    && crontab -u www-data /etc/cron.d/suitecrm

# ── Entrypoint ────────────────────────────────────────────
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=180s --retries=3 \
    CMD curl -f http://localhost/ || exit 1

ENTRYPOINT ["entrypoint.sh"]
CMD ["apache2-foreground"]
