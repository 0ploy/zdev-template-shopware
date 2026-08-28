# Shopware 6 dev image: scalecommerce PHP 8.4 CLI + zpinit as PID 1 (supervise).
#
# The base image already bakes composer, Node, pnpm, and the PHP extensions
# Shopware needs. We add zpinit/zpctl, the Symfony CLI (dev server), and
# shopware-cli — all at BUILD time. Baking shopware-cli matters: it's fetched
# from GitHub's latest-release endpoint, and doing that at runtime on every boot
# risks GitHub API rate limits (and a slow boot). Baked once, it just works.
#
# Supervise mode (no CMD): zpinit runs entrypoint.d/ (composer install, guarded
# DB install + demodata, guarded asset build) then supervises TWO services — the
# dev server and the Messenger worker (services/*.toml). A crash of either keeps
# zpinit PID 1 and the container up, so `zdev exec` still works.
FROM ghcr.io/scalecommerce/docker-php-cli:8.4.20

COPY --from=ghcr.io/0ploy/zpinit:latest /usr/local/bin/zpinit /usr/local/bin/
COPY --from=ghcr.io/0ploy/zpinit:latest /usr/local/bin/zpctl  /usr/local/bin/

# Don't let composer REFUSE to install packages that merely have open security
# advisories (audit still warns). Shopware's own core pins dompdf 3.1.4, which
# currently carries advisories; with the base image's audit blocking enabled,
# `composer create-project` / `composer install` fail outright and Shopware
# becomes uninstallable. Relaxing the block (not the warning) is the right call
# for a dev image. Applies to both the create-time scaffold and boot install.
RUN composer config -g audit.block-insecure false

# Symfony CLI (dev server).
RUN wget -qO- https://get.symfony.com/cli/installer | bash \
 && mv "$HOME/.symfony5/bin/symfony" /usr/local/bin/symfony

# shopware-cli (build/admin-api/theme operations).
RUN ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') \
 && wget -qO /tmp/sw.tar.gz "https://github.com/shopware/shopware-cli/releases/latest/download/shopware-cli_linux_${ARCH}.tar.gz" \
 && tar -xzf /tmp/sw.tar.gz -C /usr/local/bin shopware-cli \
 && rm /tmp/sw.tar.gz

COPY .zdev/zpinit/ /etc/zpinit/

WORKDIR /app
# No CMD -> zpinit runs entrypoint.d/ then supervises services/ (mode 3).
ENTRYPOINT ["zpinit"]
