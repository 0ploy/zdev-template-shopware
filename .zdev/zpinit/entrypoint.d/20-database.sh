#!/bin/sh
# Boot step 2: initialize Shopware, ONCE, idempotently.
#
# `system:install` is destructive (--force recreates the schema), so it must run
# exactly once per database. We guard it with a marker in var/ (in mutagen.ignore,
# so it lives in the volume: present across restarts, absent on a fresh clone).
# First boot after `zdev create` AND a teammate's first boot after cloning both
# see no marker -> install; a populated install is left alone. The image ships no
# mysql client, so a file marker is more reliable here than DB introspection.
#
# The marker is set right AFTER system:install (the destructive part) so a later
# hiccup (demodata, indexing) can never cause a re-install that wipes data.
# framework:demodata is best-effort: nice-to-have demo catalog, not worth failing
# the boot over (you can re-run it with `zdev run console framework:demodata`).
set -eu
cd /app

# Wait for the database server to accept connections.
until nc -z db 3306 2>/dev/null; do
  echo "[20-database] waiting for database..."
  sleep 2
done

if [ -f var/.zdev-installed ]; then
  echo "[20-database] already installed, skipping system:install"
else
  echo "[20-database] installing Shopware (schema, admin, sales channel)..."
  php bin/console system:install --create-database --basic-setup --force --no-interaction
  mkdir -p var && touch var/.zdev-installed

  echo "[20-database] generating demo data (best-effort)..."
  APP_ENV=prod php bin/console framework:demodata --no-interaction || echo "[20-database] demodata failed (non-fatal); run 'zdev run console framework:demodata' later"

  echo "[20-database] marking First Run Wizard complete + refreshing indexes..."
  php bin/console system:config:set core.frw.completedAt "$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"
  php bin/console cache:clear
  php bin/console dal:refresh:index
fi
