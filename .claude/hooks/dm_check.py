#!/usr/bin/env python3
"""Claude Code Stop hook: static-check DM code when .dm/.dme files have changed.

Runs dreamchecker (SpacemanDMM) and `auxtools check` (known BYOND compiler bugs). Both take
a few seconds and report 0 diagnostics on Bleeding-Edge, so anything they find was introduced
by the working tree's changes. Exits 2 with the findings on stderr so Claude keeps working
and fixes them.

The tools are found through DREAMCHECKER_PATH / AUXTOOLS_PATH or on PATH. A missing tool is
skipped silently. Results are cached per worktree by a fingerprint of the DM changes, so an
unchanged tree isn't re-checked on every stop. The hook also never blocks twice in a row on
the same unchanged tree, so it can't trap Claude in a loop.
"""

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

DM_PATTERNS = ["*.dm", "*.dme"]
MAX_LINES = 60


ANSI_RE = re.compile(r"\x1b\[[0-9;]*m")


def run(args, cwd, timeout=None):
    result = subprocess.run(args, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    return result.returncode, ANSI_RE.sub("", result.stdout.decode("utf-8", errors="replace"))


def git(args, cwd):
    code, out = run(["git"] + args, cwd)
    return out if code == 0 else None


def find_tool(env_var, name):
    path = os.environ.get(env_var)
    if path and os.path.isfile(path):
        return path
    return shutil.which(name)


def fingerprint(root):
    """Hash of every DM change relative to HEAD, including untracked DM files."""
    digest = hashlib.sha256()
    digest.update((git(["diff", "HEAD", "--"] + DM_PATTERNS, root) or "").encode())
    untracked = git(["ls-files", "--others", "--exclude-standard", "-z", "--"] + DM_PATTERNS, root) or ""
    for rel in sorted(filter(None, untracked.split("\0"))):
        digest.update(rel.encode())
        try:
            with open(os.path.join(root, rel), "rb") as f:
                digest.update(f.read())
        except OSError:
            pass
    return digest.hexdigest()


def byond_version(root):
    try:
        with open(os.path.join(root, "dependencies.sh"), encoding="utf-8") as f:
            text = f.read()
        major = re.search(r"BYOND_MAJOR=(\d+)", text).group(1)
        minor = re.search(r"BYOND_MINOR=(\d+)", text).group(1)
        return "{}.{}".format(major, minor)
    except (OSError, AttributeError):
        return None


def check_dreamchecker(tool, root):
    code, out = run([tool], root, timeout=240)
    if re.search(r"Found 0 diagnostics", out) and code == 0:
        return None
    lines = [l for l in out.splitlines()
             if l.strip() and not l.startswith("====") and not re.match(r"^(Parsing|Analyzing|Gathering) ", l)]
    return "dreamchecker (exit {}):\n{}".format(code, "\n".join(lines[:MAX_LINES]))


def check_auxtools(tool, root):
    args = [tool, "check", "vgstation13.dme"]
    version = byond_version(root)
    if version:
        args += ["--byond-version", version]
    code, out = run(args, root, timeout=240)
    if code == 0:
        return None
    if code == 5:
        return "auxtools check found known BYOND compiler/runtime bugs:\n" + "\n".join(out.splitlines()[:MAX_LINES])
    return "auxtools check could not read the project (exit {}):\n{}".format(code, "\n".join(out.splitlines()[:MAX_LINES]))


def main():
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        payload = {}

    start = os.environ.get("CLAUDE_PROJECT_DIR") or payload.get("cwd") or os.getcwd()
    root = (git(["rev-parse", "--show-toplevel"], start) or "").strip()
    git_dir = (git(["rev-parse", "--absolute-git-dir"], start) or "").strip()
    if not root or not git_dir or not os.path.isfile(os.path.join(root, "vgstation13.dme")):
        return 0

    status = git(["status", "--porcelain", "--untracked-files=all", "--"] + DM_PATTERNS, root)
    if not status or not status.strip():
        return 0

    dreamchecker = find_tool("DREAMCHECKER_PATH", "dreamchecker")
    auxtools = find_tool("AUXTOOLS_PATH", "auxtools")
    if not dreamchecker and not auxtools:
        return 0

    state_path = os.path.join(git_dir, "claude-dm-check.json")
    try:
        with open(state_path, encoding="utf-8") as f:
            state = json.load(f)
    except (OSError, ValueError):
        state = {}

    current = fingerprint(root)
    if state.get("clean") == current:
        return 0
    if payload.get("stop_hook_active") and state.get("failed") == current:
        # Already reported these exact findings and nothing changed since. Let Claude stop.
        return 0

    problems = []
    try:
        if dreamchecker:
            problems.append(check_dreamchecker(dreamchecker, root))
        if auxtools:
            problems.append(check_auxtools(auxtools, root))
    except (OSError, subprocess.TimeoutExpired) as e:
        print("dm_check hook: could not run a checker: {}".format(e), file=sys.stderr)
        return 1
    problems = [p for p in problems if p]

    state = {"clean": current} if not problems else {"failed": current}
    try:
        with open(state_path, "w", encoding="utf-8") as f:
            json.dump(state, f)
    except OSError:
        pass

    if not problems:
        return 0
    print("Static checks found problems in the changed DM code. Both tools report 0 diagnostics "
          "on Bleeding-Edge, so these come from the working tree's changes.\n", file=sys.stderr)
    print("\n\n".join(problems), file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
