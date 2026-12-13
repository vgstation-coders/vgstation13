# Shared settings and helpers for the vgstation13-on-OpenDream server scripts.
# Sourced by od-run, od-update and odctl. Settings can be overridden in $OD_ROOT/od.conf.

OD_ROOT="${OD_ROOT:-$HOME/od}"

# Defaults. od.conf (installed from od.conf.example) overrides any of these.
OD_REPO="https://github.com/vgstation-coders/OpenDream.git"
OD_BRANCH="master"
VG_REPO="https://github.com/vgstation-coders/vgstation13.git"
VG_BRANCH="Bleeding-Edge"
OD_PORT=1212
OD_TOPIC_PORT=25567
FAILED_BOOTS_BEFORE_ROLLBACK=3
QUICK_EXIT_SECONDS=300
KEEP_SERVER_LOGS=50
KEEP_UPDATE_LOGS=30

if [[ -f "$OD_ROOT/od.conf" ]]; then
	# shellcheck disable=SC1091
	source "$OD_ROOT/od.conf"
fi

BIN_DIR="$OD_ROOT/bin"
STATE_DIR="$OD_ROOT/state"
LOG_DIR="$OD_ROOT/logs"
SHARED_DIR="$OD_ROOT/shared"
RELEASES_DIR="$OD_ROOT/releases"
ENGINES_DIR="$OD_ROOT/engines"
SRC_DIR="$OD_ROOT/src"
CACHE_DIR="$OD_ROOT/cache"
EVENTS_LOG="$LOG_DIR/events.log"

export DOTNET_ROOT="$OD_ROOT/dotnet"
export PATH="$DOTNET_ROOT:$PATH"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1

mkdir -p "$STATE_DIR" "$LOG_DIR/server" "$LOG_DIR/update" "$SHARED_DIR/config" "$SHARED_DIR/data" \
	"$SHARED_DIR/robust-data" "$RELEASES_DIR" "$ENGINES_DIR" "$SRC_DIR" "$CACHE_DIR"

# log <message>: prints to stderr (the systemd journal for services) and appends to events.log.
log() {
	local line
	line="$(date '+%Y-%m-%d %H:%M:%S') [${OD_COMPONENT:-od}] $*"
	echo "$line" >&2
	if [[ -f "$EVENTS_LOG" && $(stat -c %s "$EVENTS_LOG") -gt 2000000 ]]; then
		mv -f "$EVENTS_LOG" "$EVENTS_LOG.1"
	fi
	echo "$line" >> "$EVENTS_LOG"
}

die() {
	log "ERROR: $*"
	exit 1
}

# release_of <symlink name>: prints the release directory a pointer (current, previous, staged) names, if any.
release_of() {
	local link="$OD_ROOT/$1"
	if [[ -L "$link" && -d "$link" ]]; then
		readlink -f "$link"
	fi
}

# topic <query>: sends a world topic to the running server. Prints the reply; exit 1 if refused, 2 on timeout.
topic() {
	python3 "$BIN_DIR/od_topic.py" --port "$OD_TOPIC_PORT" "$@"
}

# --- Process control. od-supervise runs each server run as its own process group (od-run, the server and
# its log filter) and records the group's id in state/server.pid.

server_pid() {
	local pid
	pid=$(cat "$STATE_DIR/server.pid" 2>/dev/null || true)
	if [[ $pid =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null; then
		echo "$pid"
	fi
}

server_active() {
	[[ -n $(server_pid) ]]
}

# daemon_running <name>: whether od-supervise or od-watchdog holds its lock.
daemon_running() {
	! flock -n "$STATE_DIR/$1.lock" true 2>/dev/null
}

# ensure_daemons: starts od-supervise and od-watchdog if they aren't running. Run every minute by cron.
ensure_daemons() {
	local name
	for name in od-supervise od-watchdog; do
		if ! daemon_running "$name"; then
			# setsid: the daemon outlives the shell or cron job that started it.
			setsid nohup "$BIN_DIR/$name" >> "$LOG_DIR/$name.out" 2>&1 < /dev/null &
		fi
	done
}

# stop_server [reason]: stops the current run (SIGTERM, then SIGKILL after 60s). od-supervise starts the
# next run right away, or waits if state/hold exists.
stop_server() {
	local pid i
	pid=$(server_pid)
	[[ -n $pid ]] || return 0
	touch "$STATE_DIR/restart_now"
	kill -TERM -- "-$pid" 2>/dev/null || true
	for (( i = 0; i < 60; i++ )); do
		kill -0 "$pid" 2>/dev/null || return 0
		sleep 1
	done
	kill -KILL -- "-$pid" 2>/dev/null || true
}

# kill_server: kills the current run outright, for a hung server. od-supervise restarts it after its delay.
kill_server() {
	local pid
	pid=$(server_pid)
	[[ -n $pid ]] || return 0
	kill -KILL -- "-$pid" 2>/dev/null || true
}

# player_count: prints the number of connected clients, or nothing if the server doesn't answer.
player_count() {
	local reply
	# vgstation13's "ping" topic answers with the client count plus one.
	if reply=$(topic --timeout 10 ping 2>/dev/null) && [[ $reply =~ ^[0-9]+$ ]]; then
		echo $((reply - 1))
	fi
}

# prune_files <dir> <glob> <keep>: deletes all but the newest <keep> files matching <glob> in <dir>.
prune_files() {
	local dir="$1" glob="$2" keep="$3"
	local files=()
	mapfile -t files < <(compgen -G "$dir/$glob" || true)
	(( ${#files[@]} > keep )) || return 0
	# shellcheck disable=SC2012
	ls -1t -- "${files[@]}" | tail -n +"$((keep + 1))" | xargs -r -d '\n' rm -f --
}

# prune_releases: deletes releases that current, previous and staged don't point at, and engines no kept
# release uses. Only call it while holding state/update.lock, so a build in progress is never touched.
prune_releases() {
	local keep=() pointer target dir in_use
	for pointer in current previous staged; do
		target=$(release_of "$pointer")
		if [[ -n $target ]]; then
			keep+=("$target")
		fi
	done
	for dir in "$RELEASES_DIR"/*/ "$RELEASES_DIR"/.build-*/; do
		[[ -d $dir ]] || continue
		dir=${dir%/}
		if [[ " ${keep[*]} " != *" $dir "* ]]; then
			log "Removing old release $(basename "$dir")"
			rm -rf "$dir"
		fi
	done
	for dir in "$ENGINES_DIR"/*/; do
		[[ -d $dir ]] || continue
		dir=${dir%/}
		in_use=0
		for target in "${keep[@]}"; do
			if [[ $(readlink -f "$target/engine") == "$dir" ]]; then
				in_use=1
			fi
		done
		if (( !in_use )); then
			log "Removing unused engine $(basename "$dir")"
			rm -rf "$dir"
		fi
	done
}
