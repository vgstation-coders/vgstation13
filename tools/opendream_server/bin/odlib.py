"""Shared settings and helpers for the vgstation13-on-OpenDream server scripts.

Imported by od-supervise, od-update, od-cron, odctl and install.py. Settings can be
overridden in $OD_ROOT/od.conf (KEY=value lines; see od.conf.example).
"""
import fcntl
import json
import os
import re
import shutil
import socket
import struct
import subprocess
import sys
import time


def find_root():
    """$OD_ROOT if it's set; else the install these scripts are part of (cron jobs and the ~/.local/bin/odctl
    link don't carry $OD_ROOT, so an install outside ~/od is found from here); else ~/od."""
    if os.environ.get("OD_ROOT"):
        return os.environ["OD_ROOT"]
    # realpath, so the odctl link resolves to the installed bin/. install.py always creates od.conf.
    root = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
    if os.path.isfile(os.path.join(root, "od.conf")):
        return root
    return os.path.expanduser("~/od")


OD_ROOT = find_root()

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
    "FAILED_BUILDS_BEFORE_SKIP": 3,
    "BUILD_VOTE_MAPS": 1,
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

# od-supervise listens here for odctl, od-update and od-cron.
CONTROL_SOCKET = os.path.join(STATE_DIR, "control.sock")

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


# The map vote. vgstation13 offers the maps that have a maps/voting/<map>/vgstation13.dmb, and at the end of the round
# copies the winner's over vgstation13.dmb in the game's directory. On OpenDream these hold od-update's compiled .json.
VOTE_FILE = "vgstation13.dmb"


def vote_maps(game):
    """{folder in maps/voting: compiled file} for the maps built into a release's game directory."""
    root = os.path.join(game, "maps", "voting")
    names = os.listdir(root) if os.path.isdir(root) else []
    files = {name: os.path.join(root, name, VOTE_FILE) for name in names}
    return {name: path for name, path in files.items() if os.path.isfile(path)}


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


# --- Locks. od-supervise holds an flock on state/od-supervise.lock for life, and the updater one on
# state/update.lock while it runs.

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


def updater_running():
    """Whether od-update is running: it holds state/update.lock. (For od-supervise: supervisor_running().)"""
    lock = try_lock("update")
    if lock is None:
        return True
    lock.close()
    return False


def spawn_detached(args, output=os.devnull):
    """Starts a process in its own session, so it outlives the shell or cron job that started it."""
    with open(output, "ab") as out:
        subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT,
                         start_new_session=True, close_fds=True)


# --- The supervisor. od-supervise is the only process that starts, stops or signals the server. Everything
# else asks it to over state/control.sock: one JSON object per line in, one JSON line out.

SUPERVISOR_TIMEOUT = 10


def supervisor_request(cmd, **fields):
    """Sends a command ("status", "restart") to od-supervise and returns its reply: a dict with "ok" and,
    when that's false, "error". Raises OSError if the supervisor isn't running or doesn't answer."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(SUPERVISOR_TIMEOUT)
        sock.connect(CONTROL_SOCKET)
        sock.sendall(json.dumps(dict(fields, cmd=cmd)).encode() + b"\n")
        data = b""
        while not data.endswith(b"\n"):
            chunk = sock.recv(65536)
            if not chunk:
                break
            data += chunk
    try:
        reply = json.loads(data)
    except ValueError:
        reply = None
    if not isinstance(reply, dict):
        raise OSError(f"unexpected reply from od-supervise: {data[:100]!r}")
    return reply


def supervisor_running():
    """Whether od-supervise is listening on its control socket. Only connects: it needn't answer."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(2)
        try:
            sock.connect(CONTROL_SOCKET)
        except OSError:
            return False
    return True


def ensure_supervisor():
    """Starts od-supervise if it isn't running. Run every minute by cron."""
    if not supervisor_running():
        spawn_detached([os.path.join(BIN_DIR, "od-supervise")], os.path.join(LOG_DIR, "od-supervise.out"))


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


def player_count(timeout=10, port=None):
    """The number of connected clients, or None if the server doesn't answer."""
    try:
        reply = send_topic("ping", timeout, port)
    except (OSError, TopicError):
        return None
    # vgstation13's "ping" topic answers with the client count plus one.
    if isinstance(reply, int):
        return reply - 1
    return None
