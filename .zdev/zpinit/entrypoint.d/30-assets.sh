#!/bin/sh
# Boot step 3: build admin + storefront JS/assets — once, guarded by a marker.
#
# `shopware-cli project ci` wraps the JS builds (admin SPA + storefront) +
# theme:compile + assets:install. Its output lives under public/ (in
# mutagen.ignore), so it persists in the volume but is absent on a cold boot /
# fresh clone. We guard on a var/ marker rather than a public/ path because
# system:install already creates public/theme (theme:compile) without building
# the JS bundles — so a public/theme check would wrongly skip the JS build and
# leave the storefront/admin without their compiled JS.
set -eu
cd /app

if [ -f var/.zdev-assets-built ]; then
  echo "[30-assets] assets already built, skipping"
else
  echo "[30-assets] building admin + storefront + theme (shopware-cli project ci)..."
  shopware-cli project ci --with-dev-dependencies .
  mkdir -p var && touch var/.zdev-assets-built
fi
