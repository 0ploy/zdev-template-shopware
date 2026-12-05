# zdev Shopware 6 Template

[Shopware 6](https://www.shopware.com) is an open-source e-commerce platform (PHP, Symfony, Vue). This [zdev](https://github.com/0ploy/zdev) template creates a ready-to-use local shop: storefront, administration and demo data, served over HTTPS.

## Quickstart

```bash
zdev create shopware my-shop
cd my-shop
zdev start
```

Or in the zdev desktop app: **New project** → *shopware*.

The first start takes a few minutes (install, demo data, asset build). Then:

| | |
|---|---|
| Storefront | `https://my-shop.0ploy.dev` |
| Administration | `https://my-shop.0ploy.dev/admin`, login `admin` / `shopware` |

(`0ploy.dev` is zdev's default domain; `zdev open` opens the shop.)

## Services

| Service | What | Access |
|---|---|---|
| `app` | PHP 8.5, latest Shopware 6.7, Symfony dev server, Messenger worker | the URLs above, `zdev exec app bash` |
| `db` | MariaDB 12.3 LTS | `zdev open db` (Adminer: server `db`, user `root`, password `shopware`) |
| Mail | Mailpit catches every mail the shop sends | `zdev open mail` |

## Commands

```bash
zdev run console <command>     # bin/console, e.g. cache:clear, plugin:refresh
zdev run composer <command>    # composer, e.g. require <package>
zdev run build                 # rebuild administration, storefront and theme
zdev run worker stats          # queue and worker; zdev run worker lists more
zdev run                       # all project commands
```

Twig and PHP changes show on reload. After storefront SCSS changes run `zdev run console theme:compile`; after JS changes `zdev run build` (or `zdev run shopware-cli project storefront-watch` / `admin-watch`).

## Further information

- **How it starts:** `zdev create` scaffolds the latest `shopware/production` once (`.zdev/scaffold.sh`). Every `zdev start` runs `composer install`; the first one also installs Shopware with demo data and builds the assets (`.zdev/zpinit/entrypoint.d/`). A teammate who clones the project just runs `zdev start`.
- **Supervised:** the dev server and the Messenger worker run under [zpinit](https://github.com/0ploy/zpinit). A crash keeps the container up; `zdev exec app zpctl restart app` brings it back.
- **Configuration:** `.zdev/config.yaml` (database name and password under `variables:`, environment such as `APP_ENV`). `zdev start` applies changes; `zdev restart` keeps the containers as they are.
- **Image:** `.zdev/Dockerfile`, built on ScaleCommerce's [docker-php-cli](https://github.com/ScaleCommerce/docker-php-cli) with Composer, the Symfony CLI and [shopware-cli](https://github.com/shopware/shopware-cli) pinned.
- **Search:** OpenSearch is off (`SHOPWARE_ES_ENABLED=0`); Shopware searches via SQL.
- **Storefront shows "file does not exist" for `public/theme/...`:** `zdev run build`.

[Shopware developer docs](https://developer.shopware.com/docs/) · [zdev docs](https://github.com/0ploy/zdev) · [Template authoring guide](https://github.com/0ploy/zdev/blob/main/docs/templates.md)
