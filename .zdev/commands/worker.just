# Inspect and manage the Symfony Messenger worker.
#
# The worker runs as a zpinit-supervised service inside the `app` container — see
# .zdev/zpinit/services/20_worker.toml. Keeping it in `app` (rather than a separate
# zdev service) avoids the duplicate Mutagen session and parallel `composer install`
# a second service would bring.
#
# It consumes the `async` and `low_priority` transports; zpinit (restart = "always")
# respawns it whenever it exits — every 120s (--time-limit, to pick up code changes)
# or on memory pressure (--memory-limit=512M). Its stdout/stderr go to
# /tmp/worker.log inside the container (so `zdev logs -f app` stays focused on the
# dev server).
#
# These subcommands are utilities — the worker runs unattended otherwise.

[no-exit-message]
default:
    @echo "Inspect and manage the Symfony Messenger worker."
    @echo ""
    @echo "Available subcommands:"
    @echo "  zdev worker stats     Queue depth (async/low_priority/failed) + live worker pids"
    @echo "  zdev worker drain     Drain the queue once, right now (useful after bulk imports)"
    @echo "  zdev worker logs      Tail the worker's log file (/tmp/worker.log in container)"
    @echo "  zdev worker failed    Show messages stuck in the failure transport"
    @echo "  zdev worker retry     Retry every message in the failure transport"
    @echo "  zdev worker restart   Restart the supervised worker (zpctl restart worker)"
    @echo ""
    @echo "Note: zdev refresh-index runs indexers synchronously and does NOT use the"
    @echo "worker. To see the worker actually consume something, run an action that"
    @echo "queues messages — saving a product in Admin, or zdev console"
    @echo "dal:refresh:index --use-queue."

# Queue depth (async / low_priority / failed) + live worker processes.
[no-exit-message]
stats:
    @zdev exec app php bin/console messenger:stats async low_priority failed
    @zdev exec app sh -c 'printf "\nWorker processes:\n"; ps -eo comm,args | awk "\$1==\"php\" && /messenger:consume/" || true; ps -eo comm,args | awk "\$1==\"php\" && /messenger:consume/" | grep -q . || echo "  (none — worker is between restarts, will respawn within 1s)"'

# Drain the queue once, right now (exits when empty or after 60s).
# Useful after `framework:demodata` or a bulk import to flush indexer messages.
[no-exit-message]
drain:
    zdev exec app php bin/console messenger:consume async low_priority --limit=10000 --time-limit=60 --memory-limit=512M --no-interaction

# Follow the worker's log file. The same output also lands in `zdev logs -f app`,
# interleaved with the Symfony dev-server log; this gives you just the worker.
[no-exit-message]
logs:
    zdev exec app tail -f /tmp/worker.log

# Show messages that ended up in the failure transport (after retry exhaustion).
[no-exit-message]
failed:
    zdev exec app php bin/console messenger:failed:show --max=50

# Retry every message in the failure transport.
[no-exit-message]
retry:
    zdev exec app php bin/console messenger:failed:retry --force

# Restart the supervised worker service (picks up code changes). zpinit respawns
# it immediately. `zdev exec app zpctl restart worker` is the direct equivalent.
[no-exit-message]
restart:
    zdev exec app zpctl restart worker
