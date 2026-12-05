# zdev Shopware 6 Template

A starter template for [zdev](https://github.com/0ploy/zdev) that scaffolds a Shopware 6 project with a working local development environment.

## What's included

- PHP 8.5 via ScaleCommerce's prebuilt [`docker-php-cli`](https://github.com/ScaleCommerce/docker-php-cli) image (`ghcr.io/scalecommerce/docker-php-cli:8.5.6-r1`), which ships with every extension Shopware requires (`intl`, `pdo_mysql`, `gd`, `bcmath`, `opcache`, `exif`, `zip`, plus `apcu`, `redis`, `memcached`, etc.), Node.js, npm and pnpm already baked in: no runtime extension install. The template replaces the image's Composer with a pinned one running on PHP 8.5 and removes the extra PHP 8.4 the image carries for it, so only one PHP is left
- [zpinit](https://github.com/0ploy/zpinit) as PID 1 in supervise mode, running **two** supervised services: the Symfony CLI dev server and the Messenger worker. A crash of either keeps the container up and recoverable (`zdev exec` still works)
- Composer, the Symfony CLI and `shopware-cli` **baked into `.zdev/Dockerfile`, pinned**: nothing is downloaded at boot (no GitHub rate limits), and the template can't change between two creates
- MariaDB 12.3 LTS database (Shopware's recommended database; 6.7 needs at least 10.11)
- The latest Shopware (6.7 today): [`shopware/production`](https://github.com/shopware/production) scaffolded once at create time via `composer create-project shopware/production` (the official Shopware 6 project skeleton)
- Database schema, basic sales channel, and default admin user installed via `bin/console system:install --create-database --basic-setup` on first boot (guarded by a marker, so it runs once per fresh database and never wipes an initialized one)
- [`shopware/dev-tools`](https://packagist.org/packages/shopware/dev-tools) added as a dev dependency at create time (required for `bin/console framework:demodata`)
- Demo data pre-generated on first boot (best-effort) so the storefront looks populated out of the box
- Administration **First Run Wizard skipped** via `bin/console system:config:set core.frw.completedAt`: log in to `/admin` and go straight to the dashboard
- Full asset build (admin + storefront + theme + bundle assets) run once on first boot via `shopware-cli project ci`: a single command that wraps the admin/storefront JS builds, `theme:compile`, and `assets:install`
- HTTPS via zdev's shared Traefik router, with **`SYMFONY_TRUSTED_PROXIES=private_ranges`** so Symfony generates `https://` URLs behind the reverse proxy (without this, the admin login bounces and mixed-content errors appear in the browser console)
- Permanent **Symfony Messenger worker** as a zpinit-supervised service in the app container: consumes the `async` and `low_priority` transports so emails, indexer updates, flow actions, and scheduled tasks process without anyone having to keep the admin tab open. zpinit respawns it every 120s (`--time-limit`, to pick up code changes) and on memory pressure (`--memory-limit=512M`). Same container as the dev server, so no parallel Mutagen session or composer install. Its log goes to `/tmp/worker.log`; inspect it with `zdev run worker` (see below)
- Mailpit integration (`MAILER_DSN=smtp://mail:1025`): all outgoing mail is caught
- OpenSearch disabled by default (`SHOPWARE_ES_ENABLED=0`): Shopware falls back to SQL-based search, which is plenty for dev
- Mutagen file sync (macOS) with `vendor/`, `var/`, `node_modules/`, `public/bundles/`, `public/theme/`, `public/media/`, `public/thumbnail/`, and `.zdev/` kept inside the container for speed

## Usage

```bash
zdev create shopware my-shop
cd my-shop
zdev start
```

`zdev create` scaffolds the project (a few minutes: `composer create-project` + `dev-tools`). The
first `zdev start` builds the image, installs deps, initializes the database, generates demo data,
and builds the admin + storefront assets: also several minutes. When it finishes, the shop is
running at `https://my-shop.0ploy.dev`.

In the zdev desktop app, **New project** (the + next to *This Mac*) does the same: choose *shopware*, a name and a folder, and the app creates and starts the project.

## Default credentials

- **Storefront**: `https://my-shop.0ploy.dev/`
- **Admin panel**: `https://my-shop.0ploy.dev/admin/`
  - Username: `admin`
  - Password: `shopware`

## How it works

**At create time**, `zdev create` runs [.zdev/scaffold.sh](.zdev/scaffold.sh) once, in a throwaway
container (no DB service): it scaffolds Shopware via `composer create-project shopware/production`,
adds `shopware/dev-tools`, and copies the source into your project (not `vendor/`, which installs at
boot). After it succeeds, zdev renames the hook to `.zdev/scaffold.sh.disabled`.

**On every boot**, zpinit runs the steps in [.zdev/zpinit/entrypoint.d/](.zdev/zpinit/entrypoint.d/)
and then supervises the dev server + worker:

1. `10-install.sh`: `composer install` (a no-op once `vendor/` is populated).
2. `20-database.sh`: waits for MariaDB, then **once** (guarded by a `var/` marker): `system:install
   --create-database --basic-setup`, `framework:demodata` (best-effort), skips the First Run Wizard,
   and `dal:refresh:index`. The guard is set right after `system:install` so a later hiccup can never
   trigger a re-install that wipes data. It also means a teammate's first `zdev start` after cloning
   just works: their fresh DB gets initialized.
3. `30-assets.sh`: `shopware-cli project ci --with-dev-dependencies` **once** (guarded by a marker),
   building the admin + storefront assets.

Because both the server and worker are supervised, a crash keeps the container up: `zdev exec` still
works, `zpctl status` shows service state, and `zpctl restart app` / `zpctl restart worker` recover
them after a fix.

## Development

Edit files in `src/`, `custom/plugins/`, or `config/` and refresh the browser: Symfony reloads on every request in dev mode. Administration and storefront JS changes require a rebuild (see below).

### Shortcuts

The template ships project commands in `.zdev/run/` for the most common operations ([`zdev run`](https://github.com/0ploy/zdev/blob/main/docs/project-commands.md); `zdev run` lists them):

```bash
zdev run cache-clear                             # = zdev run console cache:clear
zdev run refresh-index                           # = zdev run console dal:refresh:index
zdev run build                                   # = zdev run shopware-cli project ci --with-dev-dependencies

zdev run console                                 # bin/console with no args (lists every command)
zdev run console cache:clear                     # any bin/console command: colons pass through
zdev run console dal:refresh:index
zdev run console plugin:refresh

zdev run shopware-cli                            # shopware-cli top-level help
zdev run shopware-cli project ci
zdev run shopware-cli project doctor
zdev run shopware-cli project storefront-watch   # HMR watcher
zdev run shopware-cli extension list

zdev run worker                                  # list the worker jobs below
zdev run worker stats                            # queue depth (async, low_priority, failed) and the worker's processes
zdev run worker drain                            # one-shot drain of the queue (useful after bulk imports)
zdev run worker logs                             # tail the worker's log (/tmp/worker.log inside the container)
zdev run worker failed                           # show messages stuck in the failure transport
zdev run worker retry                            # retry every failed message
zdev run worker restart                          # restart the supervised worker (zpctl restart worker)
```

### Common commands

```bash
zdev run shopware-cli project ci --with-dev-dependencies    # Full rebuild (admin + storefront + theme + assets)
zdev run shopware-cli project storefront-build              # Rebuild storefront only
zdev run shopware-cli project admin-build                   # Rebuild admin only
zdev run shopware-cli project dump --output /app/dump.sql   # DB dump (optionally --anonymize)
zdev run shopware-cli project admin-api GET /api/product    # Pre-authenticated Admin API call
zdev run shopware-cli project doctor                        # Health-check the project
zdev run composer require <package>                         # Add a PHP package
zdev run composer update                                    # Update composer packages
zdev run console <command>                                  # Run any Shopware / Symfony console command
zdev run console cache:clear                                # Clear the cache
zdev run console plugin:refresh                             # Refresh the plugin list
zdev run console plugin:install --activate <Name>           # Install + activate a plugin
zdev run console theme:compile                              # Recompile the active theme (SCSS changes)
zdev run console dal:refresh:index                          # Rebuild search/category indexes
```

Regenerate demo data (needs `APP_ENV=prod`), or open a shell in the container:

```bash
zdev exec app bash -c "APP_ENV=prod php bin/console framework:demodata --products=50 --reset-defaults"
zdev exec app bash
```

### shopware-cli quick reference

`shopware-cli` is preinstalled in the container. Run `zdev run shopware-cli project --help` for the full list.

**Works out of the box** (no project config needed):

| Command | What it does |
|---|---|
| `project ci [--with-dev-dependencies]` | One-shot build: composer install + admin-build + storefront-build + theme:compile + assets:install |
| `project admin-build` / `project storefront-build` | Individual Webpack/Vite builds |
| `project admin-watch` / `project storefront-watch` | Dev watchers with HMR (alternative to full rebuilds) |
| `project doctor` | Project health check (finds common misconfigurations) |
| `project extension install/activate/deactivate` | Wraps `bin/console plugin:*` with less ceremony |
| `project worker [amount]` | Runs Symfony workers (mail queue, flow actions, scheduled tasks) in the background |
| `project generate-jwt` | Rotates the JWT secret used for Admin API tokens |

**Need `.shopware-project.yml`**: run `zdev run shopware-cli project config init` interactively once to create it, then:

| Command | What it does |
|---|---|
| `project admin-api [METHOD] [PATH]` | Auth'd `curl` to the Admin API: no manual token juggling |
| `project dump --anonymize --compression zstd` | DB dump with customer data scrubbed |
| `project clear-cache` | Clears the shop cache via the Admin API (for local, `bin/console cache:clear` is simpler) |

`shopware-cli` doesn't wrap `system:install`, `framework:demodata`, or `system:config:set core.frw.completedAt`: those stay on `bin/console`.

- `zdev open db`: Adminer. Connect with server `db`, user `root`, password `shopware`, database `shopware`.
- `zdev open mail`: Mailpit. All outgoing mail shows up here.
- `zdev logs -f app`: follow the app container's logs.
- `zdev start`: apply `.zdev/config.yaml` changes (env, image, command, volumes) to the containers. `zdev restart` alone won't: it keeps the container.

## Customizing

- Change DB password / name in `.zdev/config.yaml` under `variables:`, then `zdev down -v` (removes DB volume so MariaDB reinitializes with new credentials) and `zdev start`.
- Change the internal HTTP port by overriding `PORT` in `.zdev/config.yaml` `variables:` (defaults to `80`). Traefik terminates HTTPS externally, so this only affects the Symfony dev server inside the container.
- Enable OpenSearch by flipping `SHOPWARE_ES_ENABLED` / `SHOPWARE_ES_INDEXING_ENABLED` to `1`, adding an `opensearch` service to `.zdev/config.yaml`, and setting `OPENSEARCH_URL=http://opensearch:9200`. Then run `zdev run console es:index` to build the indexes.
- After editing Twig templates under `src/Resources/views/` or `custom/plugins/*/src/Resources/views/`, no rebuild is needed: just refresh.
- After editing storefront SCSS, run `zdev run console theme:compile`.
- After editing storefront JS, run `zdev run shopware-cli project storefront-build` (or `storefront-watch` for HMR).
- After editing admin JS/Vue, run `zdev run shopware-cli project admin-build` (or `admin-watch` for HMR).
- To regenerate demo data with different counts: `zdev exec app bash -c "APP_ENV=prod php bin/console framework:demodata --products=100 --orders=50 --reset-defaults"`.
- Any other `.zdev/config.yaml` change: `zdev start` compares the config with the running containers and recreates only what changed.

## Troubleshooting

### Admin login redirects or cookies are dropped

This shouldn't happen with this template: `SYMFONY_TRUSTED_PROXIES=private_ranges` is set in `.zdev/config.yaml` and `APP_URL` is set to the HTTPS zdev URL. If you forked the template and dropped either, restore them: Traefik terminates HTTPS and forwards HTTP to Symfony, so without `SYMFONY_TRUSTED_PROXIES` Shopware generates `http://` URLs inside the HTTPS page and the browser blocks the cookies / forms.

### Storefront 500s with "file does not exist" for `public/theme/...` or `public/bundles/...`

The boot step `30-assets.sh` rebuilds automatically when its marker is absent, so `zdev restart` should be enough after a `zdev down -v` cleared the volume. To rebuild manually at any time:

```bash
zdev run build   # = shopware-cli project ci --with-dev-dependencies
```

### "Apps and plugins currently incompatible with your Shopware version" warning

Expected on a fresh install: the message appears until you run `zdev run console plugin:refresh`. The template leaves the plugin list empty, so there are no actual incompatibilities.

### Config change isn't taking effect

`zdev restart` keeps the container. For env, image, command, or volume changes in `.zdev/config.yaml`, run `zdev start`: it compares the config with the running containers and recreates only what changed. Code changes (via bind mount / Mutagen) don't need any restart.

### `ghcr.io/scalecommerce/docker-php-cli:8.5.6-r1` image pull fails

The image is published to GitHub Container Registry and should pull without authentication. If Docker reports an auth or not-found error, make sure your Docker daemon can reach `ghcr.io` (check proxy/VPN settings) and that you're not rate-limited. As a fallback, swap the `FROM` line in `.zdev/Dockerfile` for a public equivalent (e.g. `php:8.5-cli-alpine` plus the extensions, installed with `install-php-extensions`).

## Requirements

- [zdev](https://github.com/0ploy/zdev/blob/main/docs/installation.md) installed
- Docker running (Docker Desktop, OrbStack or Colima)
- Network access to `ghcr.io` to pull the `ghcr.io/scalecommerce/docker-php-cli:8.5.6-r1` image (see [ScaleCommerce/docker-php-cli](https://github.com/ScaleCommerce/docker-php-cli))

## Learn more

- Shopware 6 developer documentation: https://developer.shopware.com/docs/
- Shopware installation guide: https://developer.shopware.com/docs/guides/installation/
- Shopware production repo (what we scaffold via `composer create-project`): https://github.com/shopware/production
- Shopware core repo: https://github.com/shopware/shopware
- Shopware CLI (useful for packaging extensions): https://github.com/shopware/shopware-cli
- zdev documentation: https://github.com/0ploy/zdev
- Base PHP image: https://github.com/ScaleCommerce/docker-php-cli
