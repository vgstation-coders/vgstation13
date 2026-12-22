# vgstation13 OpenDream server

Python scripts that run vgstation13 on [vgstation-coders/OpenDream](https://github.com/vgstation-coders/OpenDream), on a Linux box under a normal user account with no root access. They're the OpenDream counterpart of `tools/Watchdog` (BYOND only), and speak the same protocol to the game: the `force_restart` and `ping` topics, and the `data/UPDATE_READY.txt` / `data/SERVER_READY.txt` handshake in `code/modules/ext_scripts/watchdog.dm`. They provide:

- **Crash watchdog.** `od-supervise` runs the server and restarts it after any exit. It also kills and restarts it if it stops answering world topics (a hang) or never finishes booting.
- **Automatic updater.** Every 15 minutes, `od-update` checks `vgstation-coders/OpenDream` `master` and `vgstation-coders/vgstation13` `Bleeding-Edge`. When either has new commits, it builds the engine, compiles the game and stages the result as a new release. Commits that fail to build 3 times in a row (`FAILED_BUILDS_BEFORE_SKIP`) are skipped until new ones arrive.
- **Post-round reset.** vgstation13's `/world/Reboot()` doesn't call the native reboot. It sets `force_restart`, expecting an external watchdog to restart the process. `od-supervise` polls that and restarts the server at round end, and a staged update goes live during that restart.
- **Map vote.** `od-update` also compiles the other maps and puts each in `maps/voting/<map>/vgstation13.dmb`, where vgstation13 looks for them (on OpenDream that's the compiled `.json` under the name BYOND uses). A current release that has none gets them while the server runs. It stops compiling maps when less than 2 GB of disk space is left. The map that wins at round end is played from the next round on, also across updates, until another one wins. If it fails to boot, or an update doesn't have it, the server goes back to the map in `vgstation13.dme`. `BUILD_VOTE_MAPS=0` turns this off from the next release on.
- **Rollback.** If a new release fails to boot 3 times in a row, the server goes back to the previous release, and the updater skips the bad one until new commits arrive.

Everything runs from the user's crontab, so nothing needs root. Cron starts `od-supervise` at boot and checks every minute that it's still running. It keeps running after you log out, and the server can't outlive it. (systemd user services would need root to turn on lingering, and stop at logout without it.)

## Install

```sh
git clone --depth 1 --branch Bleeding-Edge https://github.com/vgstation-coders/vgstation13.git /tmp/vg-tools
python3 /tmp/vg-tools/tools/opendream_server/install.py
```

Everything is plain Python 3 (3.9 or later, with only the standard library), plus `git` and `crontab`. `install.py` installs a private .NET 10 SDK under `~/od/dotnet` (downloaded from Microsoft and checked against its published SHA-512) and the scripts under `~/od/bin`. It adds its block to the user's crontab, builds the first release in the background (a few minutes, and up to a minute more for each map of the map vote), and starts the server. Re-run it to upgrade the scripts: the server keeps running, and the new scripts take over at its next restart. It keeps `~/od/od.conf`, everything under `~/od/shared`, and any other crontab entries. With `--no-start` it installs without starting the server, which then stays stopped until `odctl start`; an upgrade with `--no-start` leaves a running server running. To install somewhere other than `~/od`, set `OD_ROOT` when running `install.py`; the installed scripts, cron jobs and the `odctl` link find that directory on their own.

### rust_g

vgstation13 loads rust_g (`librust_g64.so`) for sprite sheets, logging, HTTP and more. The prebuilt library from tgstation/rust-g 7.1.0 needs glibc 2.39. On an older system such as Debian 12 (glibc 2.36) it fails to load, and every rust_g call in the game throws a runtime error. In that case `od-update` builds rust_g from source, but only if `cargo` (from rustup, in `~/.cargo/bin`) and a C compiler (`cc`) are both installed. Installing a C compiler needs root (`apt-get install build-essential`). Until then the updater keeps the prebuilt library and logs a warning.

## Everyday use

`odctl` is linked into `~/.local/bin`:

| Command | What it does |
| --- | --- |
| `odctl status` | Supervisor, server, cron, releases, players online, recent events |
| `odctl logs [-f]` | Current server log |
| `odctl events` | Lifecycle history: starts, exits, round resets, hang kills, updates, rollbacks |
| `odctl restart` | Restart now (applies a staged update) |
| `odctl stop` / `odctl start` | Stop and keep stopped, even across updates and reboots / bring it back |
| `odctl update [--force]` | Check for updates now / rebuild the current commits |
| `odctl update-log` | Follow the newest build log |
| `odctl rollback` | Back to the previous release; marks the current one bad |
| `odctl releases` | List releases and the ones marked bad |
| `odctl topic <query>` | Send a world topic, e.g. `odctl topic status` |

## How an update goes live

1. `od-update` builds `releases/od<sha>-vg<sha>/` and points `~/od/staged` at it.
2. `od-supervise` sees it at its next poll of the world. If nobody is online, it restarts the server right away. Otherwise it writes `data/UPDATE_READY.txt`. vgstation13 then announces the update, ends the round early if everyone leaves, and writes `data/SERVER_READY.txt` when the round is over.
3. `od-supervise` sees `SERVER_READY.txt` (or `force_restart` after a normal round end) and stops the server. It also stops it if everyone leaves before the round starts and nobody comes back for `EMPTY_UPDATE_RESTART` seconds (5 minutes by default), because an empty lobby never starts the round the game waits for. It starts the server again, and on the way moves `current` to the staged release and keeps the old one as `previous`.

## Layout (`~/od`)

| Path | Contents |
| --- | --- |
| `od.conf` | Settings (ports, branches, watchdog timings). See `od.conf.example`. |
| `shared/config/` | **The game config.** Seeded from `config-example`; edit here. It's copied over the release's `config/` at every start. |
| `shared/code/` | **This host's own DM code**, not part of vgstation13 (for example a window only this server shows). `od-update` copies every `.dm` here into the game and includes it after vgstation13's own files. After a change, `odctl update --force` builds it in. |
| `shared/data/` | The game's `data/` folder (logs, saves, persistence), shared by all releases. Files vgstation13 tracks there are copied in by each build, except ones changed here since the last copy. |
| `shared/players2.sqlite` | Characters and preferences, shared by the releases. To use an existing file: stop both servers, delete `players2.sqlite-wal` and `players2.sqlite-shm` here if they exist, then copy it here, with its own `-wal` file if it has one. An install from before this file existed has its characters in `current/game/players2.sqlite`. |
| `shared/server_config.toml` | Robust/OpenDream server config (hostname, tick rate, hub, ...), seeded from the engine package on first start. `net.port` and `opendream.topic_port` come from `od.conf`. |
| `shared/robust-data/` | Robust's data directory |
| `current`, `previous`, `staged` | Links to releases |
| `releases/` | Built releases: `engine` link plus the compiled `game/` tree |
| `engines/` | OpenDreamServer and DMCompiler builds, one per OpenDream commit |
| `src/` | Shallow git checkouts the updater builds from |
| `logs/server/` | One log per server run; `latest.log` is the current one |
| `logs/update/` | One log per build |
| `logs/events.log` | Lifecycle history |
| `logs/od-supervise.out` | The supervisor's own output |
| `state/` | Locks, the supervisor's control socket (`control.sock`, used by `odctl`) and the counts of failed boots and builds (`failed_boots`, `failed_builds`). `bad_releases` lists releases the updater skips; `data_seeded.json` records the `data/` files last copied from a release; `hold` means `odctl stop` is in effect. |

## Limits

- Players are disconnected when the server restarts at round end and must reconnect from the launcher.
- The server listens on `OD_PORT` (default 1212, UDP and TCP). Forwarding it to players is up to the host's firewall or router.
