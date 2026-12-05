# Shopware 6 dev image: scalecommerce PHP 8.5 CLI + zpinit as PID 1 (supervise).
#
# The base image already bakes composer, Node, pnpm, and the PHP extensions
# Shopware needs. We add zpinit/zpctl, the Symfony CLI (dev server) and
# shopware-cli, all at BUILD time and pinned: nothing is downloaded on boot (no
# GitHub rate limits, no slow boot), and a template can't change between two
# creates.
#
# Supervise mode (no CMD): zpinit runs entrypoint.d/ (composer install, guarded
# DB install + demodata, guarded asset build) then supervises TWO services: the
# dev server and the Messenger worker (services/*.toml). A crash of either keeps
# zpinit PID 1 and the container up, so `zdev exec` still works.
FROM ghcr.io/scalecommerce/docker-php-cli:8.5.6-r1

COPY --from=ghcr.io/0ploy/zpinit:0.12.0 /usr/local/bin/zpinit /usr/local/bin/
COPY --from=ghcr.io/0ploy/zpinit:0.12.0 /usr/local/bin/zpctl  /usr/local/bin/

# Don't let composer REFUSE to install packages that merely have open security
# advisories (audit still warns). Shopware's own core pins dompdf 3.1.4, which
# currently carries advisories; with the base image's audit blocking enabled,
# `composer create-project` / `composer install` fail outright and Shopware
# becomes uninstallable. Relaxing the block (not the warning) is the right call
# for a dev image. Applies to both the create-time scaffold and boot install.
#
# The base image installs Alpine's composer package, which brings a second,
# bare PHP (php84) that Alpine builds it for. Remove both, so only the image's
# PHP is left and nothing can pick the wrong one, and add Composer pinned.
RUN PHP=$(readlink -f /usr/bin/php) \
 && apk del --no-cache composer php84 php84-phar php84-curl php84-iconv php84-mbstring php84-openssl php84-zip >/dev/null \
 && ln -sf "$PHP" /usr/bin/php \
 && ! command -v php84
COPY --from=composer:2.11.3 /usr/bin/composer /usr/bin/composer.phar
RUN printf '#!/bin/sh\nexec php /usr/bin/composer.phar "$@"\n' > /usr/bin/composer \
 && chmod 755 /usr/bin/composer \
 && composer config -g audit.block-insecure false

# Symfony CLI (dev server) and shopware-cli (builds, admin API, themes), from
# their releases.
ARG SYMFONY_CLI_VERSION=5.23.0
ARG SHOPWARE_CLI_VERSION=0.22.1
RUN ARCH=$(uname -m) \
 && SF_ARCH=$(echo "$ARCH" | sed 's/x86_64/amd64/;s/aarch64/arm64/') \
 && SW_ARCH=$(echo "$ARCH" | sed 's/aarch64/arm64/') \
 && wget -qO- "https://github.com/symfony-cli/symfony-cli/releases/download/v${SYMFONY_CLI_VERSION}/symfony-cli_linux_${SF_ARCH}.tar.gz" \
    | tar -xz -C /usr/local/bin symfony \
 && wget -qO- "https://github.com/shopware/shopware-cli/releases/download/${SHOPWARE_CLI_VERSION}/shopware-cli_Linux_${SW_ARCH}.tar.gz" \
    | tar -xz -C /usr/local/bin shopware-cli

# The dev server always runs on the image's PHP: the Symfony CLI otherwise
# looks for a version a project names (Sylius Standard's .platform.app.yaml
# says php:8.4).
ENV SYMFONY_CLI_PHP_BINARY_PATH=/usr/bin/php

COPY .zdev/zpinit/ /etc/zpinit/

WORKDIR /app
# No CMD -> zpinit runs entrypoint.d/ then supervises services/ (mode 3).
ENTRYPOINT ["zpinit"]
