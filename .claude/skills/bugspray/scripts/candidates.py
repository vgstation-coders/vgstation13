#!/usr/bin/env python3
"""Issue feed and triage memory for /bugspray.

  candidates.py list [--limit N] [--focus TEXT] [--label NAME] [--retriage] [--json]
      Oldest open issues first, compacted for triage. Skips issues with a linked PR, with an
      assignee, with a label that marks them as not an objective bug, or already recorded in
      the triage cache.
  candidates.py record NUMBER:VERDICT[:NOTE] ...
      Remember a triage or work outcome so later runs skip the issue.
  candidates.py cache
      Print the triage cache.

The cache lives in the repository's git directory (shared by all worktrees, never committed):
<git-common-dir>/bugspray/triage.json
"""

import argparse
import datetime
import json
import os
import re
import shutil
import subprocess
import sys

REPO = "vgstation-coders/vgstation13"
VERDICTS = {
    "accepted": "picked for a fix batch (not skipped by later runs until it gets a final verdict)",
    "not-objective": "opinion, balance or design complaint rather than a defect",
    "feature": "feature request or content suggestion",
    "unclear": "not enough information to locate or reproduce",
    "obsolete": "the content involved no longer exists",
    "not-reproducible": "reproduced faithfully in a live world and the bug no longer happens; comment with the steps",
    "unverified": "a worker could not recreate the scenario in a live world, so it was neither fixed nor dismissed",
    "too-big": "an objective bug, but fixing it needs a redesign or a maintainer decision",
    "engine": "BYOND engine bug, not fixable in DM",
    "pr-opened": "a /bugspray PR claims it",
    "failed": "a worker tried and could not fix it",
}
# Labels that mark an issue as something other than a clearly-defined, objective bug.
SKIP_LABELS = {
    "Feature Request", "Unfulfilled Feature Requests", "Discussion", "Balance", "Controversial",
    "Muh Immulsions", "IT'S A FEAAAATUUUUREEEEEEEEE", "Not a Bug", "Unable to Reproduce",
    "Needs Pics / Needs Moar Info", "T-Thanks BYOND", "Sprites", "Needs Spritework",
    "Spritework Done Needs Coder", "Codework Done Needs Mapper", "⛔ Requires Server Vote ⛔",
    "Content", "Fluff :teddy_bear:", "Powercreep", "skub", "why", "Emoji This :+1: :-1:",
    "WiP", "Port", "Update WIKI",
}
# Excluded server-side as well, to keep pages full. GitHub caps the query length, so only the big ones.
QUERY_SKIP_LABELS = ["Feature Request", "Discussion", "Balance", "Sprites"]
WEB_REPORT_RE = re.compile(r"\(WEB REPORT BY: ([^ )]+)[^)]*\)\s*")
SECTION_RE = re.compile(r"^#+\s*(Revision|Byond Version|Description|Steps to Reproduce|What you Expected|What Actually Happened)\s*$",
                        re.IGNORECASE | re.MULTILINE)
SECTION_SHORT = {"description": "Desc", "steps to reproduce": "Steps", "what you expected": "Expected",
                 "what actually happened": "Actual"}


def git_common_dir():
    out = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if out.returncode != 0:
        sys.exit("not inside a git checkout")
    return out.stdout.decode().strip()


def cache_path():
    return os.path.join(git_common_dir(), "bugspray", "triage.json")


def load_cache():
    try:
        with open(cache_path(), encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {"version": 1, "issues": {}}


def save_cache(cache):
    path = cache_path()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(cache, f, indent=1, ensure_ascii=False)
    os.replace(tmp, path)


def gh_search(query, limit):
    gh = shutil.which("gh")
    if not gh:
        sys.exit("the GitHub CLI (gh) is required")
    args = [gh, "issue", "list", "--repo", REPO, "--state", "open", "--search", query, "--limit", str(limit),
            "--json", "number,title,labels,createdAt,author,body,comments,url"]
    out = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if out.returncode != 0:
        sys.exit("gh issue list failed: " + out.stderr.decode(errors="replace"))
    return json.loads(out.stdout.decode("utf-8", errors="replace"))


def clean(text):
    text = re.sub(r"<!--.*?-->", "", text or "", flags=re.DOTALL)
    return re.sub(r"\s+", " ", text).strip()


def compact_body(body):
    """Shrink an issue body for triage. In-game web reports become one structured line."""
    body = body or ""
    web = WEB_REPORT_RE.search(body)
    info = {"web_report": bool(web), "reporter": web.group(1) if web else None, "revision": None, "byond": None}
    sections = list(SECTION_RE.finditer(body))
    if web and sections:
        parts = []
        for i, match in enumerate(sections):
            end = sections[i + 1].start() if i + 1 < len(sections) else len(body)
            value = clean(body[match.end():end])
            name = match.group(1).lower()
            if name == "revision":
                info["revision"] = value.split()[0] if value else None
            elif name == "byond version":
                info["byond"] = value
            elif value:
                parts.append("{}: {}".format(SECTION_SHORT[name], value))
        text = " | ".join(parts)
    else:
        text = clean(WEB_REPORT_RE.sub("", body))
    info["text"] = text[:900] + ("…" if len(text) > 900 else "")
    return info


def compact(issue):
    labels = [l["name"] for l in issue["labels"]]
    body = compact_body(issue.get("body"))
    comments = issue.get("comments") or []
    title = WEB_REPORT_RE.sub("", issue["title"]).strip()
    return {
        "number": issue["number"],
        "title": title,
        "created": issue["createdAt"][:10],
        "labels": labels,
        "author": (issue.get("author") or {}).get("login"),
        "web_report": body["web_report"],
        "revision": body["revision"],
        "byond": body["byond"],
        "body": body["text"],
        "comment_count": len(comments),
        "last_comments": [
            {"author": (c.get("author") or {}).get("login"), "date": c.get("createdAt", "")[:10],
             "text": clean(c.get("body"))[:300]}
            for c in comments[-2:]
        ],
    }


def cmd_list(args):
    cache = load_cache()["issues"]
    query = ["sort:created-asc", "-linked:pr", "no:assignee"] + ['-label:"{}"'.format(l) for l in QUERY_SKIP_LABELS]
    if args.label:
        query.append('label:"{}"'.format(args.label))
    if args.focus:
        query.append(args.focus)
        query.append("in:title,body")
    base_query = " ".join(query)

    results, scanned, skipped_cache, skipped_label = [], 0, 0, 0
    cursor = None
    seen = set()
    while len(results) < args.limit and scanned < args.max_scan:
        q = base_query + (" created:>={}".format(cursor) if cursor else "")
        page = gh_search(q, 100)
        page = [i for i in page if i["number"] not in seen]
        if not page:
            break
        for issue in page:
            seen.add(issue["number"])
            scanned += 1
            entry = cache.get(str(issue["number"]))
            if entry and not args.retriage and entry.get("verdict") != "accepted":
                skipped_cache += 1
                continue
            if SKIP_LABELS & {l["name"] for l in issue["labels"]}:
                skipped_label += 1
                continue
            results.append(compact(issue))
            if len(results) >= args.limit:
                break
        cursor = page[-1]["createdAt"]

    if args.json:
        print(json.dumps({"query": base_query, "scanned": scanned, "skipped_cached": skipped_cache,
                          "skipped_label": skipped_label, "issues": results}, indent=1, ensure_ascii=False))
        return
    print("# {} candidates (scanned {}, skipped {} already triaged, {} by label). Query: {}".format(
        len(results), scanned, skipped_cache, skipped_label, base_query))
    for c in results:
        meta = [c["created"], ", ".join(c["labels"]) or "no labels", "{} comments".format(c["comment_count"])]
        if c["web_report"]:
            meta.append("web report rev {} BYOND {}".format((c["revision"] or "?")[:10], c["byond"] or "?"))
        print("\n#{} {}\n  ({})".format(c["number"], c["title"], "; ".join(meta)))
        if c["body"]:
            print("  " + c["body"])
        for com in c["last_comments"]:
            print("  > {} {}: {}".format(com["author"], com["date"], com["text"]))


def cmd_record(args):
    cache = load_cache()
    today = datetime.date.today().isoformat()
    for item in args.entries:
        parts = item.split(":", 2)
        if len(parts) < 2 or not parts[0].lstrip("#").isdigit() or parts[1] not in VERDICTS:
            sys.exit("bad entry '{}': expected NUMBER:VERDICT[:NOTE], verdict one of {}".format(item, ", ".join(VERDICTS)))
        number = parts[0].lstrip("#")
        cache["issues"][number] = {"verdict": parts[1], "note": parts[2] if len(parts) > 2 else "", "date": today}
    save_cache(cache)
    print("recorded {} verdict(s) in {}".format(len(args.entries), cache_path()))


def cmd_cache(_args):
    cache = load_cache()["issues"]
    counts = {}
    for entry in cache.values():
        counts[entry["verdict"]] = counts.get(entry["verdict"], 0) + 1
    print("{} issues in {}: {}".format(len(cache), cache_path(), ", ".join("{} {}".format(v, k) for k, v in sorted(counts.items()))))
    for number, entry in sorted(cache.items(), key=lambda kv: int(kv[0])):
        print("#{} {} {} {}".format(number, entry["date"], entry["verdict"], entry.get("note", "")))


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("list", help="oldest untriaged open issues")
    p.add_argument("--limit", type=int, default=30, help="candidates to return (default 30)")
    p.add_argument("--focus", help="free-text search over titles and bodies, e.g. 'chemistry' or 'airlock'")
    p.add_argument("--label", help="only issues with this exact label")
    p.add_argument("--retriage", action="store_true", help="include issues already in the triage cache")
    p.add_argument("--max-scan", type=int, default=1000, help="stop after looking at this many issues")
    p.add_argument("--json", action="store_true")
    p.set_defaults(func=cmd_list)
    p = sub.add_parser("record", help="remember triage or work outcomes")
    p.add_argument("entries", nargs="+", metavar="NUMBER:VERDICT[:NOTE]",
                   help="verdicts: " + "; ".join("{} = {}".format(k, v) for k, v in VERDICTS.items()))
    p.set_defaults(func=cmd_record)
    p = sub.add_parser("cache", help="print the triage cache")
    p.set_defaults(func=cmd_cache)
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
