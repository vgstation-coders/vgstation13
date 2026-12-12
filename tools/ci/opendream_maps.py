#!/usr/bin/env python3
"""Picks the maps that .github/workflows/opendream_maps.yml tests on OpenDream.

Prints a JSON list for a job matrix, [{"map": "odyssey", "override": 19, "boot": true}, ...], from the maps a server
can select with MAP_OVERRIDE (__DEFINES/__compile_options.dm, resolved through maps/_map_override.dm, or
to the map vgstation13.dme includes for a value that includes none). Run it from the repository root.

  all                   every map
  named <map>...        those maps, by the name of their file in maps/ ("odyssey" for maps/odyssey.dm)
  changed <files.txt>   the maps a change touches; files.txt lists the changed paths, one per line

A map's files are maps/<map>.dm, everything it includes (following .dm includes), and every file under a
folder it includes from, other than maps/ itself. maps/odyssey/ belongs to both odyssey and theseus, for
example. Paths are compared case-insensitively, since BYOND resolves includes that way.
A change to the workflow or to the files it runs selects test_tiny, so the workflow tests itself.
A change to a map's known problems (tools/ci/opendream_known_problems/<map>.txt, see opendream_map_test.py)
selects that map.
A change to maps/_map_override.dm selects every map, since it decides what each MAP_OVERRIDE value
compiles. Those maps get "boot": false, so they are only compiled, unless their own files changed too.
"""
import json
import re
import sys
from pathlib import PurePosixPath

COMPILE_OPTIONS = "__DEFINES/__compile_options.dm"
MAP_OVERRIDE_FILE = "maps/_map_override.dm"
DME = "vgstation13.dme"
SELF = {
    ".github/workflows/opendream_maps.yml",
    "tools/ci/opendream_maps.py",
    "tools/ci/opendream_map_test.py",
    # Read or edited by opendream_map_test.py.
    "tools/ci/od_lints.dm",
    "tools/travis/build.py",
    "tools/travis/config/config.txt",
    "dependencies.sh",
}
SELF_TEST_MAP = "test_tiny"
KNOWN_PROBLEMS_DIR = "tools/ci/opendream_known_problems"

DEFINE_RE = re.compile(r"^\s*(?://\s*)?#define\s+MAP_OVERRIDE\s+(\d+)\b")
OVERRIDE_RE = re.compile(r"^\s*#(?:el)?if\s+MAP_OVERRIDE\s*==\s*(\d+)\s*$")
BRANCH_END_RE = re.compile(r"^\s*#(?:elif|else|endif)\b")
# The .dme's map line, as tools/travis/build.py matches it.
DME_MAP_RE = re.compile(r'^#include "maps\\([a-zA-Z0-9][a-zA-Z0-9_]*)\.dm"')
INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"')


def read_lines(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as file:
            return file.read().splitlines()
    except FileNotFoundError:
        return None


def dme_map():
    for line in read_lines(DME) or []:
        match = DME_MAP_RE.match(line)
        if match:
            return match.group(1) + ".dm"
    return None


def list_maps():
    """Every MAP_OVERRIDE map, in __compile_options.dm order, named by the file _map_override.dm includes."""
    overrides = []
    for line in read_lines(COMPILE_OPTIONS) or []:
        match = DEFINE_RE.match(line)
        if match and int(match.group(1)) not in overrides:
            overrides.append(int(match.group(1)))

    files = {}
    current = None
    for line in read_lines(MAP_OVERRIDE_FILE) or []:
        match = OVERRIDE_RE.match(line)
        if match:
            current = int(match.group(1))
            files.setdefault(current, None)
            continue
        if BRANCH_END_RE.match(line):
            current = None
            continue
        include = INCLUDE_RE.match(line)
        if include and current is not None and files[current] is None:
            files[current] = include.group(1)
    # A value that includes no map leaves MAP_OVERRIDE undefined, so the .dme's own map compiles.
    for override, file in files.items():
        if file is None:
            files[override] = dme_map()

    maps = []
    for override in overrides:
        if not files.get(override):
            print(f"::warning::{MAP_OVERRIDE_FILE} has no map for MAP_OVERRIDE {override}", file=sys.stderr)
            continue
        name = PurePosixPath(files[override].replace("\\", "/")).stem
        maps.append({"map": name, "override": override, "boot": True})
    if not maps:
        sys.exit(f"Found no maps in {COMPILE_OPTIONS} and {MAP_OVERRIDE_FILE}")
    return maps


def normalize(path):
    return str(PurePosixPath(path.replace("\\", "/"))).lower()


def map_files(name):
    """The files and folders that belong to maps/<name>.dm, lowercased."""
    files = set()
    folders = set()
    pending = [f"maps/{name}.dm"]
    while pending:
        path = pending.pop()
        key = normalize(path)
        if key in files:
            continue
        files.add(key)
        parent = PurePosixPath(key).parent
        if parent != PurePosixPath("maps") and str(parent).startswith("maps/"):
            folders.add(str(parent) + "/")
        if not key.endswith(".dm"):
            continue
        for line in read_lines(path) or []:
            include = INCLUDE_RE.match(line)
            if include:
                target = PurePosixPath(path).parent / include.group(1).replace("\\", "/")
                pending.append(_collapse(target))
    return files, folders


def _collapse(path):
    """Resolves "..": PurePosixPath keeps it."""
    parts = []
    for part in path.parts:
        if part == ".." and parts:
            parts.pop()
        elif part != ".":
            parts.append(part)
    return "/".join(parts)


def changed_maps(changed_list):
    changed = {normalize(line.strip()) for line in read_lines(changed_list) or [] if line.strip()}
    map_table_changed = normalize(MAP_OVERRIDE_FILE) in changed
    selected = []
    for entry in list_maps():
        files, folders = map_files(entry["map"])
        touched = changed & files or any(path.startswith(folder) for path in changed for folder in folders)
        touched = touched or normalize(f"{KNOWN_PROBLEMS_DIR}/{entry['map']}.txt") in changed
        if touched or (entry["map"] == SELF_TEST_MAP and changed & SELF):
            selected.append(entry)
        elif map_table_changed:
            selected.append(dict(entry, boot=False))
    return selected


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "all":
        maps = list_maps()
    elif len(sys.argv) >= 3 and sys.argv[1] == "named":
        everything = {entry["map"]: entry for entry in list_maps()}
        names = " ".join(sys.argv[2:]).split()
        unknown = [name for name in names if name not in everything]
        if unknown:
            sys.exit(f"Unknown map(s): {' '.join(unknown)}. Known maps: {' '.join(everything)}")
        maps = [everything[name] for name in dict.fromkeys(names)]
    elif len(sys.argv) == 3 and sys.argv[1] == "changed":
        maps = changed_maps(sys.argv[2])
    else:
        sys.exit(__doc__)
    print(json.dumps(maps))


if __name__ == "__main__":
    main()
