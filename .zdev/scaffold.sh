#!/bin/sh
# Create-time scaffold hook. `zdev create` runs this ONCE, in a throwaway
# container (no DB service, entrypoint overridden to a shell). It generates the
# project SOURCE only; deps install, the database initializes, and assets build
# at first boot (see zpinit/entrypoint.d/). The DB can't be set up here — there
# is no db service in the throwaway.
#
# composer create-project needs an empty dir, but /app holds .zdev/, so we
# scaffold into /tmp and copy the source to /app — not vendor/ or var/
# (container-only, in mutagen.ignore; installed/regenerated at boot). We also add
# shopware/dev-tools to the committed composer.json: framework:demodata refuses
# to run without it (the command is registered either way, but errors at runtime).
# (The security-advisory install block is relaxed image-wide — see .zdev/Dockerfile —
# so create-project / require can install Shopware's dompdf pin.)
#
# After a successful `zdev create`, zdev renames this to scaffold.sh.disabled.
set -eu

composer create-project shopware/production /tmp/app --no-interaction
cd /tmp/app
composer require --dev --no-interaction shopware/dev-tools
find . -mindepth 1 -maxdepth 1 \
  ! -name vendor ! -name var \
  -exec cp -a {} /app/ \;
rm -rf /tmp/app
