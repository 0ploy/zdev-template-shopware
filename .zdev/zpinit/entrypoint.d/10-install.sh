#!/bin/sh
# Boot step 1: install PHP dependencies. Runs every boot; a no-op once vendor/
# is populated (vendor lives in the Mutagen volume and persists across restarts).
# Waits for zdev's initial-sync marker first (a dockerfile ENTRYPOINT bypasses
# zdev's automatic command: sync gate), so composer.json is present.
set -eu
cd /app

while [ ! -f /.zdev-sync-ready ]; do sleep 0.2; done

composer install --no-interaction
