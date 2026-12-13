"""Shared settings and helpers for the vgstation13-on-OpenDream server scripts.

Imported by od-run, od-supervise, od-watchdog, od-update, od-cron, odctl and install.py. Settings can be
overridden in $OD_ROOT/od.conf (KEY=value lines; see od.conf.example).
"""
import fcntl
import os
import re
import shutil
import signal
import socket
import struct
import subprocess
import sys
import time

OD_ROOT = os.environ.get("OD_ROOT") or os.path.expanduser("~/od")

# Defaults. od.conf (installed from od.conf.example) overrides any of these.
DEFAULTS = {
    "OD_REPO": "https://github.com/vgstation-coders/OpenDream.git",
    "OD_BRANCH": "master",
    "VG_REPO": "https://github.com/vgstation-coders/vgstation13.git",
    "VG_BRANCH": "Bleeding-Edge",
    "OD_PORT": 1212,
    "OD_TOPIC_PORT": 25567,
    "POLL_INTERVAL": 20,
    "TOPIC_TIMEOUT": 15,
    "HANG_FAILURES": 6,
    "BOOT_TIMEOUT": 1800,
    "EMPTY_UPDATE_RESTART": 300,
    "QUICK_EXIT_SECONDS": 300,
    "FAILED_BOOTS_BEFORE_ROLLBACK": 3,
    "KEEP_SERVER_LOGS": 50,
    "KEEP_UPDATE_LOGS": 30,
}

BIN_DIR = os.path.join(OD_ROOT, "bin")
STATE_DIR = os.path.join(OD_ROOT, "state")
LOG_DIR = os.path.join(OD_ROOT, "logs")
SHARED_DIR = os.path.join(OD_ROOT, "shared")
RELEASES_DIR = os.path.join(OD_ROOT, "releases")
ENGINES_DIR = os.path.join(OD_ROOT, "engines")
SRC_DIR = os.path.join(OD_ROOT, "src")
CACHE_DIR = os.path.join(OD_ROOT, "cache")
DOTNET_ROOT = os.path.join(OD_ROOT, "dotnet")
EVENTS_LOG = os.path.join(LOG_DIR, "events.log")
DATA_DIR = os.path.join(SHARED_DIR, "data")

DAEMONS = ("od-supervise", "od-watchdog")

# od-run exits with this when there's nothing to run; od-supervise then waits instead of restarting.
EXIT_NOTHING_TO_RUN = 78

component = "od"


def load_settings():
    """Returns the defaults overridden by od.conf. Values keep the type of their default."""
    settings = dict(DEFAULTS)
    path = os.path.join(OD_ROOT, "od.conf")
    try:
        with open(path) as f:
            lines = f.readlines()
    except OSError:
        return settings
    for line in lines:
        m = re.match(r"""^\s*(?:export\s+)?([A-Z_][A-Z0-9_]*)=(?:"([^"]*)"|'([^']*)'|([^\s#]*))\s*(?:#.*)?$""", line)
        if not m or m.group(1) not in settings:
            continue
        key = m.group(1)
        value = next(g for g in m.groups()[1:] if g is not None)
        if isinstance(DEFAULTS[key], int):
            try:
                settings[key] = int(value)
            except ValueError:
                log(f"Ignoring {key}={value!r} in od.conf: not a whole number")
        else:
            settings[key] = value
    return settings


conf = dict(DEFAULTS)


def setup(name):
    """Names the calling component in the log, reads od.conf, creates the layout and sets up .NET's environment."""
    global component, conf
    component = name
    for d in (STATE_DIR, os.path.join(LOG_DIR, "server"), os.path.join(LOG_DIR, "update"),
              os.path.join(SHARED_DIR, "config"), DATA_DIR, os.path.join(SHARED_DIR, "robust-data"),
              RELEASES_DIR, ENGINES_DIR, SRC_DIR, CACHE_DIR):
        os.makedirs(d, exist_ok=True)
    conf = load_settings()
    os.environ["DOTNET_ROOT"] = DOTNET_ROOT
    os.environ["PATH"] = DOTNET_ROOT + os.pathsep + os.environ.get("PATH", "/usr/bin:/bin")
    os.environ["DOTNET_CLI_TELEMETRY_OPTOUT"] = "1"
    os.environ["DOTNET_NOLOGO"] = "1"
    return conf


# --- Logging and files

def log(message):
    """Prints to stderr (the daemon's .out file, or the terminal) and appends to events.log."""
    line = f"{time.strftime('%Y-%m-%d %H:%M:%S')} [{component}] {message}"
    print(line, file=sys.stderr, flush=True)
    try:
        os.makedirs(LOG_DIR, exist_ok=True)
        if os.path.exists(EVENTS_LOG) and os.path.getsize(EVENTS_LOG) > 2_000_000:
            os.replace(EVENTS_LOG, EVENTS_LOG + ".1")
        with open(EVENTS_LOG, "a") as f:
            f.write(line + "\n")
    except OSError:
        pass


def die(message):
    log(f"ERROR: {message}")
    sys.exit(1)


def state_path(name):
    return os.path.join(STATE_DIR, name)


def read_state(name):
    try:
        with open(state_path(name)) as f:
            return f.read().strip()
    except OSError:
        return ""


def write_state(name, value=""):
    with open(state_path(name), "w") as f:
        f.write(value)


def append_state(name, line):
    with open(state_path(name), "a") as f:
        f.write(line + "\n")


def remove(path):
    try:
        os.remove(path)
    except FileNotFoundError:
        pass


def touch(path):
    with open(path, "a"):
        pass


def symlink(target, link):
    """Points link at target, replacing whatever link was, atomically (like ln -sfn)."""
    tmp = f"{link}.tmp{os.getpid()}"
    remove(tmp)
    os.symlink(target, tmp)
    os.replace(tmp, link)


def tail_lines(path, count):
    """Returns the last count lines of a file (without their line endings), or [] if it can't be read."""
    try:
        with open(path, "rb") as f:
            f.seek(0, os.SEEK_END)
            end = f.tell()
            block = b""
            pos = end
            while pos > 0 and block.count(b"\n") <= count:
                step = min(65536, pos)
                pos -= step
                f.seek(pos)
                block = f.read(step) + block
    except OSError:
        return []
    return block.decode("utf-8", "replace").splitlines()[-count:] if count > 0 else []


def prune_files(directory, pattern, keep):
    """Deletes all but the newest keep files in directory whose names match the regex pattern."""
    files = []
    for name in os.listdir(directory):
        path = os.path.join(directory, name)
        if re.fullmatch(pattern, name) and os.path.isfile(path) and not os.path.islink(path):
            files.append(path)
    files.sort(key=os.path.getmtime, reverse=True)
    for path in files[keep:]:
        remove(path)


def copy_tree(src, dst, overwrite=True):
    """Copies the contents of src into dst, keeping modes and times. With overwrite=False existing files are
    kept (like cp -rn)."""
    for root, dirs, files in os.walk(src):
        target_root = os.path.join(dst, os.path.relpath(root, src))
        os.makedirs(target_root, exist_ok=True)
        for name in files:
            target = os.path.join(target_root, name)
            if overwrite or not os.path.lexists(target):
                shutil.copy2(os.path.join(root, name), target, follow_symlinks=False)


# --- Releases

def release_of(pointer):
    """Returns the release directory a pointer (current, previous, staged) names, or None."""
    link = os.path.join(OD_ROOT, pointer)
    if os.path.islink(link) and os.path.isdir(link):
        return os.path.realpath(link)
    return None


def release_info(release):
    """Returns release.info as a dict ({} if it's missing)."""
    info = {}
    try:
        with open(os.path.join(release, "release.info")) as f:
            for line in f:
                key, sep, value = line.rstrip("\n").partition("=")
                if sep:
                    info[key] = value
    except OSError:
        pass
    return info


def prune_releases():
    """Deletes releases that current, previous and staged don't point at, and engines no kept release uses.
    Only call it while holding state/update.lock, so a build in progress is never touched."""
    keep = {r for r in (release_of(p) for p in ("current", "previous", "staged")) if r}
    for name in sorted(os.listdir(RELEASES_DIR)):
        path = os.path.join(RELEASES_DIR, name)
        if os.path.isdir(path) and not os.path.islink(path) and os.path.realpath(path) not in keep:
            log(f"Removing old release {name}")
            shutil.rmtree(path, ignore_errors=True)
    engines_in_use = {os.path.realpath(os.path.join(r, "engine")) for r in keep}
    for name in sorted(os.listdir(ENGINES_DIR)):
        path = os.path.join(ENGINES_DIR, name)
        if os.path.isdir(path) and not os.path.islink(path) and os.path.realpath(path) not in engines_in_use:
            log(f"Removing unused engine {name}")
            shutil.rmtree(path, ignore_errors=True)


# --- Locks. Each daemon, and the updater, holds an flock on state/<name>.lock while it runs.

def try_lock(name):
    """Takes state/<name>.lock without waiting. Returns the open lock file (keep it open to hold the lock),
    or None if another process holds it. Python doesn't pass the file to child processes."""
    f = open(state_path(f"{name}.lock"), "a")
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        f.close()
        return None
    return f


def daemon_running(name):
    """Whether od-supervise, od-watchdog or the updater ("update") holds its lock."""
    lock = try_lock(name)
    if lock is None:
        return True
    lock.close()
    return False


def spawn_detached(args, output=os.devnull):
    """Starts a process in its own session, so it outlives the shell or cron job that started it."""
    with open(output, "ab") as out:
        subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT,
                         start_new_session=True, close_fds=True)


def ensure_daemons():
    """Starts od-supervise and od-watchdog if they aren't running. Run every minute by cron."""
    for name in DAEMONS:
        if not daemon_running(name):
            spawn_detached([os.path.join(BIN_DIR, name)], os.path.join(LOG_DIR, f"{name}.out"))


# --- Process control. od-supervise runs each server run as its own process group (od-run and the server)
# and records the group's id in state/server.pid.

def alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def server_pid():
    """The process group of the current run, or None."""
    pid = read_state("server.pid")
    if pid.isdigit() and alive(int(pid)):
        return int(pid)
    return None


def server_active():
    return server_pid() is not None


def stop_server():
    """Stops the current run (SIGTERM, then SIGKILL after 60s). od-supervise starts the next run right away,
    or waits if state/hold exists."""
    pid = server_pid()
    if pid is None:
        return
    touch(state_path("restart_now"))
    try:
        os.killpg(pid, signal.SIGTERM)
    except OSError:
        pass
    for _ in range(60):
        if not alive(pid):
            return
        time.sleep(1)
    try:
        os.killpg(pid, signal.SIGKILL)
    except OSError:
        pass


def kill_server():
    """Kills the current run outright, for a hung server. od-supervise restarts it after its delay."""
    pid = server_pid()
    if pid is not None:
        try:
            os.killpg(pid, signal.SIGKILL)
        except OSError:
            pass


# --- World topics

TOPIC_HEADER = b"\x00\x83"
TYPE_FLOAT = 0x2A
TYPE_STRING = 0x06


class TopicError(Exception):
    pass


def send_topic(query, timeout=10.0, port=None):
    """Sends a BYOND-style world topic to the local server. Returns the reply: a number, a string, or None
    when the world's Topic() returned null. Raises OSError (ConnectionRefusedError, TimeoutError, ...) or
    TopicError."""
    if port is None:
        port = conf["OD_TOPIC_PORT"]
    # OpenDream reads 5 padding bytes and a leading "?" before the query, then a trailing null.
    payload = b"\x00" * 5 + ("?" + query).encode("ascii") + b"\x00"
    packet = TOPIC_HEADER + struct.pack(">H", len(payload)) + payload
    with socket.create_connection(("127.0.0.1", port), timeout=timeout) as sock:
        sock.settimeout(timeout)
        sock.sendall(packet)
        data = b""
        while True:
            chunk = sock.recv(65536)
            if not chunk:
                break
            data += chunk

    if not data:
        return None
    if len(data) < 5 or data[:2] != TOPIC_HEADER:
        raise TopicError(f"unexpected reply {data[:16]!r}")
    kind, body = data[4], data[5:]
    if kind == TYPE_FLOAT:
        value = struct.unpack("<f", body[:4])[0]
        return int(value) if value.is_integer() else value
    if kind == TYPE_STRING:
        return body.rstrip(b"\x00").decode("ascii", "replace")
    raise TopicError(f"unknown reply type 0x{kind:02x}")


def player_count():
    """The number of connected clients, or None if the server doesn't answer."""
    try:
        reply = send_topic("ping", timeout=10)
    except (OSError, TopicError):
        return None
    # vgstation13's "ping" topic answers with the client count plus one.
    if isinstance(reply, int):
        return reply - 1
    return None


# --- Runs

def book_run_end(result, code, status):
    """Called by od-supervise after each run: records how it ended, and rolls back to the previous release
    when the current one keeps failing to boot."""
    # state/run: "<start epoch> <release> <invocation id>", written by od-run once it's really starting.
    parts = read_state("run").split()
    if len(parts) < 3:
        return
    started, release, invocation = int(parts[0]), parts[1], parts[2]
    duration = int(time.time()) - started
    log(f"Server stopped after {duration}s: result={result} code={code} status={status} ({release})")

    answered = read_state("answered")
    boot_timeout = read_state("boot_timeout")
    # odctl stop/restart leave this marker so a stop by hand isn't mistaken for a failed boot.
    manual = os.path.exists(state_path("manual_stop"))
    remove(state_path("manual_stop"))
    if answered == invocation:
        write_state("failed_boots", "0")
        return
    if manual:
        return
    # A run counts as a failed boot when the world never answered a topic and it either exited quickly or
    # the watchdog killed it for taking too long to boot.
    if duration >= conf["QUICK_EXIT_SECONDS"] and boot_timeout != invocation:
        return

    previous_failures = read_state("failed_boots")
    failed = (int(previous_failures) if previous_failures.isdigit() else 0) + 1
    write_state("failed_boots", str(failed))
    limit = conf["FAILED_BOOTS_BEFORE_ROLLBACK"]
    log(f"{release} failed to boot ({failed} of {limit} before rollback)")
    if failed < limit:
        return

    current = release_of("current")
    previous = release_of("previous")
    if not previous or previous == current:
        log(f"No previous release to roll back to; will keep retrying {release}")
        return
    current_name = os.path.basename(current) if current else release
    append_state("bad_releases", f"{current_name} failed to boot {failed} times")
    symlink(previous, os.path.join(OD_ROOT, "current"))
    remove(os.path.join(OD_ROOT, "previous"))
    write_state("failed_boots", "0")
    log(f"Rolled back from {current_name} to {os.path.basename(previous)}; the updater will skip {current_name}")
