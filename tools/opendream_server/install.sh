#!/usr/bin/env bash
# Installs (or upgrades) the vgstation13 OpenDream server scripts for the current user, under ~/od.
# Needs no root: the server is kept running by the user's crontab, which also starts it at boot.
#
#   ./install.sh            install, then start the server (building the first release if there is none)
#   ./install.sh --no-start install only
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
OD_ROOT="${OD_ROOT:-$HOME/od}"

mkdir -p "$OD_ROOT/bin" "$HOME/.local/bin"
install -m 755 "$here"/bin/od-run "$here"/bin/od-supervise "$here"/bin/od-watchdog "$here"/bin/od-update \
	"$here"/bin/od-cron "$here"/bin/odctl "$here"/bin/od_topic.py "$OD_ROOT/bin/"
install -m 644 "$here"/bin/od-lib.sh "$OD_ROOT/bin/"
install -m 644 "$here"/README.md "$OD_ROOT/README.md"
install -m 644 "$here"/od.conf.example "$OD_ROOT/od.conf.example"
[[ -f $OD_ROOT/od.conf ]] || cp "$here"/od.conf.example "$OD_ROOT/od.conf"
ln -sfn "$OD_ROOT/bin/odctl" "$HOME/.local/bin/odctl"

# OpenDream needs .NET 10. Install it privately under ~/od/dotnet so the system's dotnet is untouched.
if ! "$OD_ROOT/dotnet/dotnet" --list-sdks 2>/dev/null | grep -q '^10\.'; then
	echo "Installing the .NET 10 SDK into $OD_ROOT/dotnet"
	wget -q -O "$OD_ROOT/dotnet-install.sh" https://dot.net/v1/dotnet-install.sh
	bash "$OD_ROOT/dotnet-install.sh" --channel 10.0 --install-dir "$OD_ROOT/dotnet" --no-path
	rm -f "$OD_ROOT/dotnet-install.sh"
fi

# Creates the directory layout.
OD_COMPONENT=install
# shellcheck source=bin/od-lib.sh
source "$OD_ROOT/bin/od-lib.sh"

# Earlier versions ran under systemd user services, which stop at logout without lingering (root only).
units_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
if [[ -f $units_dir/od-server.service ]]; then
	echo "Removing the old systemd user services"
	systemctl --user disable --now od-update.timer od-watchdog.service od-server.service 2>/dev/null || true
	rm -f "$units_dir"/od-server.service "$units_dir"/od-watchdog.service "$units_dir"/od-update.service "$units_dir"/od-update.timer
	systemctl --user daemon-reload 2>/dev/null || true
fi

# The crontab block between the markers is ours; anything else in the crontab is kept.
begin="# BEGIN vgstation13 OpenDream server (tools/opendream_server/install.sh)"
end="# END vgstation13 OpenDream server"
# Installs from before the scripts moved into vgstation13 used this begin marker.
old_begin="# BEGIN vgstation13 OpenDream server (tools/vgstation-server/install.sh)"
{
	crontab -l 2>/dev/null \
		| awk -v b="$begin" -v o="$old_begin" -v e="$end" '$0 == b || $0 == o { skip = 1 } !skip { print } $0 == e { skip = 0 }' \
		|| true
	cat <<EOF
$begin
@reboot $OD_ROOT/bin/od-cron
* * * * * $OD_ROOT/bin/od-cron
*/15 * * * * $OD_ROOT/bin/od-update > /dev/null 2>&1
$end
EOF
} | crontab -
log "Installed the server scripts from $here"

# Restart the daemons so they run the new scripts. The server keeps running: the supervisor's
# replacement starts a new run only once the current one ends.
for daemon in od-watchdog od-supervise; do
	pkill -f "^(/usr/bin/)?(bash|python3) $OD_ROOT/bin/$daemon\$" 2>/dev/null || true
	for (( i = 0; i < 20; i++ )); do
		daemon_running "$daemon" || break
		sleep 0.5
	done
done

if [[ ${1:-} != --no-start ]]; then
	if [[ -z $(release_of current) && -z $(release_of staged) ]]; then
		echo "Building the first release in the background. Follow it with: odctl update-log"
		setsid nohup "$OD_ROOT/bin/od-update" > /dev/null 2>&1 < /dev/null &
	fi
	ensure_daemons
fi
