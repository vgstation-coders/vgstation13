#!/usr/bin/env python3
"""Find SpacemanDMM's dm-langserver and run it on this process's stdio.

Lookup order:
  1. DM_LANGSERVER_PATH environment variable
  2. dm-langserver on PATH
  3. the copy bundled with the "DreamMaker Language Client" VS Code extension
     (platymuus.dm-langclient), in VS Code, VS Code Insiders, VSCodium or Cursor

Releases: https://github.com/SpaceManiac/SpacemanDMM/releases
"""

import glob
import os
import re
import shutil
import subprocess
import sys

EXTENSION_DIRS = ["~/.vscode/extensions", "~/.vscode-insiders/extensions", "~/.vscode-oss/extensions", "~/.cursor/extensions"]


def version_key(path):
    match = re.search(r"dm-langclient-(\d+(?:\.\d+)*)", path)
    return [int(p) for p in match.group(1).split(".")] if match else []


def find_langserver():
    env = os.environ.get("DM_LANGSERVER_PATH")
    if env and os.path.isfile(env):
        return env
    on_path = shutil.which("dm-langserver")
    if on_path:
        return on_path
    found = []
    for base in EXTENSION_DIRS:
        found += glob.glob(os.path.join(os.path.expanduser(base), "platymuus.dm-langclient-*", "bin", "dm-langserver*"))
    found = [f for f in found if os.path.isfile(f)]
    if found:
        return max(found, key=version_key)
    return None


def main():
    server = find_langserver()
    if not server:
        sys.stderr.write(
            "dm-langserver not found. Install the 'DreamMaker Language Client' VS Code extension, "
            "put dm-langserver on PATH, or set DM_LANGSERVER_PATH. Releases: "
            "https://github.com/SpaceManiac/SpacemanDMM/releases\n")
        return 1
    # Inherit stdin/stdout so LSP traffic flows straight between Claude Code and the server.
    return subprocess.call([server] + sys.argv[1:])


if __name__ == "__main__":
    sys.exit(main())
