#!/usr/bin/env python3
"""Installs (or upgrades) the vgstation13 OpenDream server scripts for the current user, under ~/od.
Needs no root: the server is kept running by the user's crontab, which also starts it at boot.

  ./install.py             install, then start the server (building the first release if there is none)
  ./install.py --no-start  install only
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request

HERE = os.path.dirname(os.path.realpath(__file__))
OD_ROOT = os.environ.get("OD_ROOT") or os.path.expanduser("~/od")
BIN_DIR = os.path.join(OD_ROOT, "bin")
DOTNET_DIR = os.path.join(OD_ROOT, "dotnet")
DOTNET_CHANNEL = "10.0"
DOTNET_INDEX = "https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json"

EXECUTABLES = ("od-run", "od-supervise", "od-watchdog", "od-update", "od-cron", "odctl")
MODULES = ("odlib.py",)
# Left behind by the shell-script versions.
OBSOLETE = ("od-lib.sh", "od_topic.py")

CRON_BEGIN = "# BEGIN vgstation13 OpenDream server (tools/opendream_server/install.py)"
CRON_END = "# END vgstation13 OpenDream server"
# Begin markers of earlier versions, whose blocks are replaced too.
OLD_CRON_BEGINS = (
    "# BEGIN vgstation13 OpenDream server (tools/opendream_server/install.sh)",
    "# BEGIN vgstation13 OpenDream server (tools/vgstation-server/install.sh)",
)


def install_file(src, dst, mode):
    tmp = dst + ".new"
    shutil.copyfile(src, tmp)
    os.chmod(tmp, mode)
    os.replace(tmp, dst)


def install_scripts():
    os.makedirs(BIN_DIR, exist_ok=True)
    os.makedirs(os.path.expanduser("~/.local/bin"), exist_ok=True)
    for name in EXECUTABLES:
        install_file(os.path.join(HERE, "bin", name), os.path.join(BIN_DIR, name), 0o755)
    for name in MODULES:
        install_file(os.path.join(HERE, "bin", name), os.path.join(BIN_DIR, name), 0o644)
    for name in OBSOLETE:
        try:
            os.remove(os.path.join(BIN_DIR, name))
        except FileNotFoundError:
            pass
    install_file(os.path.join(HERE, "README.md"), os.path.join(OD_ROOT, "README.md"), 0o644)
    install_file(os.path.join(HERE, "od.conf.example"), os.path.join(OD_ROOT, "od.conf.example"), 0o644)
    if not os.path.exists(os.path.join(OD_ROOT, "od.conf")):
        shutil.copyfile(os.path.join(HERE, "od.conf.example"), os.path.join(OD_ROOT, "od.conf"))
    link = os.path.expanduser("~/.local/bin/odctl")
    tmp = link + ".new"
    if os.path.lexists(tmp):
        os.remove(tmp)
    os.symlink(os.path.join(BIN_DIR, "odctl"), tmp)
    os.replace(tmp, link)


def fetch_json(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return json.load(response)


def install_dotnet():
    """OpenDream needs .NET 10. Installs the latest SDK privately under ~/od/dotnet, so the system's dotnet is
    untouched, from Microsoft's release metadata (what dotnet-install.sh uses), checking its SHA-512."""
    dotnet = os.path.join(DOTNET_DIR, "dotnet")
    try:
        sdks = subprocess.run([dotnet, "--list-sdks"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              text=True).stdout
    except OSError:
        sdks = ""
    if re.search(rf"^{re.escape(DOTNET_CHANNEL.split('.')[0])}\.", sdks, re.M):
        return

    channel = next(c for c in fetch_json(DOTNET_INDEX)["releases-index"] if c["channel-version"] == DOTNET_CHANNEL)
    version = channel["latest-sdk"]
    sdk_files = None
    for release in fetch_json(channel["releases.json"])["releases"]:
        for sdk in [release.get("sdk")] + release.get("sdks", []):
            if sdk and sdk.get("version") == version:
                sdk_files = sdk["files"]
    if sdk_files is None:
        sys.exit(f"Couldn't find .NET SDK {version} in the release metadata")
    package = next(f for f in sdk_files if f["rid"] == "linux-x64" and f["name"].endswith(".tar.gz"))

    print(f"Installing the .NET {version} SDK into {DOTNET_DIR}")
    os.makedirs(OD_ROOT, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OD_ROOT, prefix=".dotnet-install-") as tmp:
        archive = os.path.join(tmp, "dotnet-sdk.tar.gz")
        digest = hashlib.sha512()
        with urllib.request.urlopen(package["url"], timeout=120) as response, open(archive, "wb") as f:
            while chunk := response.read(1 << 20):
                digest.update(chunk)
                f.write(chunk)
        if digest.hexdigest().lower() != package["hash"].lower():
            sys.exit(f"The download of {package['url']} doesn't match its SHA-512; not installing it")
        os.makedirs(DOTNET_DIR, exist_ok=True)
        with tarfile.open(archive) as sdk:
            if hasattr(tarfile, "data_filter"):
                sdk.extractall(DOTNET_DIR, filter="tar")
            else:
                sdk.extractall(DOTNET_DIR)


def remove_systemd_units():
    """Earlier versions ran under systemd user services, which stop at logout without lingering (root only)."""
    units_dir = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"), "systemd", "user")
    if not os.path.isfile(os.path.join(units_dir, "od-server.service")):
        return
    print("Removing the old systemd user services")
    subprocess.run(["systemctl", "--user", "disable", "--now", "od-update.timer", "od-watchdog.service",
                    "od-server.service"], stderr=subprocess.DEVNULL)
    for unit in ("od-server.service", "od-watchdog.service", "od-update.service", "od-update.timer"):
        try:
            os.remove(os.path.join(units_dir, unit))
        except FileNotFoundError:
            pass
    subprocess.run(["systemctl", "--user", "daemon-reload"], stderr=subprocess.DEVNULL)


def install_crontab():
    """The crontab block between the markers is ours; anything else in the crontab is kept."""
    listing = subprocess.run(["crontab", "-l"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    kept = []
    skipping = False
    for line in listing.stdout.splitlines() if listing.returncode == 0 else []:
        if line == CRON_BEGIN or line in OLD_CRON_BEGINS:
            skipping = True
        if not skipping:
            kept.append(line)
        if line == CRON_END:
            skipping = False
    kept += [
        CRON_BEGIN,
        f"@reboot {BIN_DIR}/od-cron",
        f"* * * * * {BIN_DIR}/od-cron",
        f"*/15 * * * * {BIN_DIR}/od-update > /dev/null 2>&1",
        CRON_END,
    ]
    subprocess.run(["crontab", "-"], input="\n".join(kept) + "\n", text=True, check=True)


def daemon_processes(name):
    """The pids of running copies of a daemon: shell-script or Python versions, run from ~/od/bin."""
    path = os.path.join(BIN_DIR, name)
    pids = []
    for entry in os.listdir("/proc"):
        if not entry.isdigit() or int(entry) == os.getpid():
            continue
        try:
            with open(f"/proc/{entry}/cmdline", "rb") as f:
                argv = f.read().split(b"\0")
        except OSError:
            continue
        if (len(argv) >= 2 and argv[1].decode(errors="replace") == path
                and re.fullmatch(r"(ba)?sh|python3(\.\d+)?", os.path.basename(argv[0].decode(errors="replace")))):
            pids.append(int(entry))
    return pids


def restart_daemons(odlib):
    """Stops the daemons so cron (or the start below) brings them back running the new scripts. The server
    keeps running: the new supervisor starts a new run only once the current one ends."""
    for name in odlib.DAEMONS:
        for pid in daemon_processes(name):
            try:
                os.kill(pid, 15)
            except OSError:
                pass
        for _ in range(20):
            if not odlib.daemon_running(name):
                break
            time.sleep(0.5)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--no-start", action="store_true", help="install only; don't start the server")
    args = parser.parse_args()

    install_scripts()
    install_dotnet()

    sys.path.insert(0, BIN_DIR)
    import odlib
    odlib.setup("install")  # creates the directory layout

    remove_systemd_units()
    install_crontab()
    odlib.log(f"Installed the server scripts from {HERE}")
    restart_daemons(odlib)

    if not args.no_start:
        if not odlib.release_of("current") and not odlib.release_of("staged"):
            print("Building the first release in the background. Follow it with: odctl update-log")
            odlib.spawn_detached([os.path.join(BIN_DIR, "od-update")])
        odlib.ensure_daemons()


if __name__ == "__main__":
    main()
