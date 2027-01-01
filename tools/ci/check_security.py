#!/usr/bin/env python3
"""Looks for risky patterns in the DM code, and reports the ones that aren't in the baseline yet.

    python tools/ci/check_security.py            list the new ones
    python tools/ci/check_security.py FILE...    list the new ones in these files, as CI does for a PR
    python tools/ci/check_security.py --update   write what is there now to the baseline

A hit isn't a bug by itself. To resolve one, do what its message says. If the line is fine as it is, say why in a
comment on that line:

    var/mob/target = locate(href_list["target"]) // scan-ok: checked against the crew list below

security_baseline.txt has every hit from before this check. Being listed there says nothing about a line, good or bad.
Each row is a rule, a file, and a hash of each line, so moving a line doesn't make it new. After fixing a listed line, run
--update and commit the file: a row that is no longer true would hide the next new hit in that file.
"""
import argparse
import hashlib
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASELINE = Path(__file__).with_name("security_baseline.txt")
FOLDERS = ("__DEFINES", "code", "interface", "maps")
SKIPPED = ("code/modules/unit_tests/",)

RULES = {
    "sql-text": "This query is built from variables. Write :name in the query, and pass the value in NewQuery's list. "
                "In an SQLite query, write ? and pass the value after the text.",
    "locate-link": "A link can name any object. Look it up in the list the window shows: locate(...) in that_list.",
    "topic-parent": "This Topic() never calls ..(), which checks range and whether the user can act. "
                    "Start with if(..()) return, or do those checks here.",
    "topic-range": "Only /obj/item and /obj/machinery check range in ..(), so this Topic() has to do it. "
                   "Start with if(usr.incapacitated() || !in_range(src, usr)) return.",
}

# A MySQL query, and an SQLite one: new /database/query("..."), or Add("...") with text that starts like a query.
# Besides plain text, either may contain the table prefix, and one of two fixed texts.
SQL_CALL = re.compile(r'\bNewQuery\(|\bdatabase/query(?:/\w+\s*=\s*new)?\('
                      r'|\.Add\((?=\s*\{?"\s*(?:SELECT|INSERT|UPDATE|DELETE|REPLACE|CREATE|ALTER|DROP|PRAGMA)\b)')
SQL_ALLOWED = re.compile(r'(?:\w+\.)?(?:sqlfdbkdb|library_table)|[^"]+\?\s*"[^"\[]*"\s*:\s*"[^"\[]*"\)?')
LINK = r"(?:href_list|params|topic_params)\[[^\]]*\]"
LOCATE = re.compile(rf"\blocate\(\s*{LINK}\s*\)(?!\s*\)*\s*in\b(?!\s+world\b))")
# Only the Topic() of an /obj is checked.
TOPIC = re.compile(r"^(/obj/[\w/]+?)/(?:proc/)?Topic\(.*\n((?:[ \t].*\n|[ \t]*\n)*)", re.M)
# The types whose Topic() checks range and whether the user can act. ..() does nothing on any other /obj.
CHECKED_PARENTS = re.compile(r"/obj/(?:item|machinery)(?:/|$)")
RANGE_CHECK = re.compile(r"\b(?:in_range|is_in_range|Adjacent|get_dist)\(|\busr\s*[!=]=\s*(?:src\.)?occupant\b")
TOKEN = re.compile(r"""//[^\n]*|/\*|\*/|\{"|"\}|\\.|["'\[\]\n]""", re.S)


def without_comments(text):
    """Blanks out the comments, keeping every line and column where it was."""
    out, last = [], 0
    stack = []  # what we are inside of: a kind of string, or [ in a string
    comment = 0
    for token in TOKEN.finditer(text):
        value, start = token.group(), token.start()
        if comment:
            comment += (value == "/*") - (value == "*/")
            if not comment:
                out.append(re.sub(r"[^\n]", " ", text[last:token.end()]))
                last = token.end()
            continue
        inside = stack[-1] if stack else ""
        in_code = inside in ("", "[")
        if in_code and value.startswith("//"):
            out.append(text[last:start])
            out.append(" " * len(value))
            last = token.end()
        elif in_code and value == "/*":
            out.append(text[last:start])
            last, comment = start, 1
        elif in_code and value in ('"', "'", '{"'):
            stack.append(value)
        elif in_code and value == "[" and inside == "[":
            stack.append("[")
        elif value == "]" and inside == "[":
            stack.pop()
        elif inside in ('"', '{"') and value == "[":
            stack.append("[")
        elif (inside, value) in (('"', '"'), ("'", "'"), ('{"', '"}'), ('"', "\n"), ("'", "\n")):
            stack.pop()
    out.append(text[last:])
    return "".join(out)


def first_argument(text, start):
    """The first argument of the call whose ( is right before start, and whether each part is inside a string."""
    argument, embedded = [], []
    stack = []
    begin = start
    for i in range(start, min(len(text), start + 20000)):
        char, inside = text[i], stack[-1] if stack else ""
        if inside == '"':
            if text[i - 1] == "\\" and text[i - 2] != "\\":
                continue
            if char == "[":
                stack.append("[")
                begin = i + 1
            elif char == '"':
                stack.pop()
            continue
        if char == '"':
            stack.append('"')
        elif char in "([":
            stack.append(char)
        elif char in ")]":
            if not stack:
                break
            stack.pop()
            if char == "]" and stack == ['"']:
                embedded.append(text[begin:i].strip())
        elif char == "," and not stack:
            break
        if not stack or (stack[-1] != '"' and '"' not in stack):
            argument.append(char)
    return "".join(argument).replace('"', "").strip(), embedded


def find(text):
    """Yields (rule, line number) for everything in one file."""
    if not re.search(r"NewQuery|database/query|\.Add\(|locate|Topic\(", text):
        return
    code = without_comments(text)
    for number, line in enumerate(code.split("\n"), 1):
        if LOCATE.search(line):
            yield "locate-link", number
    for call in SQL_CALL.finditer(code):
        if re.search(r"proc/$", code[:call.start()]):
            continue
        outside, embedded = first_argument(code, call.end())
        if re.sub(r"[+{}\s]", "", outside) or not all(SQL_ALLOWED.fullmatch(part) for part in embedded):
            yield "sql-text", code.count("\n", 0, call.start()) + 1
    for topic in TOPIC.finditer(code):
        owner, body = topic.groups()
        if CHECKED_PARENTS.match(owner):
            rule, checked = "topic-parent", "..(" in body
        else:
            rule, checked = "topic-range", RANGE_CHECK.search(body)
        if not checked:
            yield rule, code.count("\n", 0, topic.start()) + 1


def scan():
    """{(rule, file): [(line number, hash of the line)]}"""
    hits = defaultdict(list)
    for folder in FOLDERS:
        for path in sorted((ROOT / folder).rglob("*.dm")):
            name = path.relative_to(ROOT).as_posix()
            if name.startswith(SKIPPED):
                continue
            text = path.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
            lines = text.split("\n")
            for rule, number in find(text):
                line = lines[number - 1]
                if "scan-ok:" not in line:
                    digest = hashlib.sha256("".join(line.split()).encode()).hexdigest()[:8]
                    hits[rule, name].append((number, digest))
    return hits


def read_baseline():
    known = {}
    if BASELINE.exists():
        for row in BASELINE.read_text(encoding="utf-8").splitlines():
            rule, name, digests = row.split("\t")
            known[rule, name] = Counter(digests.split())
    return known


def new_hits(hits, known):
    """Hits in files that have more of them than the baseline does. Editing or moving a known line isn't new."""
    for (rule, name), found in sorted(hits.items()):
        left = Counter(known.get((rule, name), ()))
        extra = len(found) - sum(left.values())
        unknown = []
        for number, digest in found:
            if left[digest]:
                left[digest] -= 1
            else:
                unknown.append(number)
        if extra > 0:
            for number in unknown:
                yield rule, name, number


def fixed_hits(hits, known):
    """How many hits each baseline row lists that its file no longer has. That many new ones could hide there."""
    for (rule, name), digests in sorted(known.items()):
        fixed = sum(digests.values()) - len(hits.get((rule, name), ()))
        if fixed > 0:
            yield rule, name, fixed


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("files", nargs="*", help="only report hits in these files")
    parser.add_argument("--update", action="store_true", help="write the current hits to the baseline")
    parser.add_argument("--fail-on-new", action="store_true", help="exit with an error if there are new hits")
    args = parser.parse_args()
    hits = scan()
    known = read_baseline()
    if args.update:
        for rule, name, number in new_hits(hits, known):
            print(f"New in the baseline: {name}:{number}: {rule}")
        rows = ("\t".join((rule, name, " ".join(sorted(digest for _, digest in found))))
                for (rule, name), found in sorted(hits.items()))
        BASELINE.write_text("".join(row + "\n" for row in rows), encoding="utf-8", newline="\n")
        print(f"Wrote {sum(map(len, hits.values()))} hits to {BASELINE.name}.")
        return 0

    new = [hit for hit in new_hits(hits, known) if not args.files or hit[1] in args.files]
    fixed = [row for row in fixed_hits(hits, known) if not args.files or row[1] in args.files]
    for rule, name, number in new:
        if os.environ.get("GITHUB_ACTIONS"):
            print(f"::warning file={name},line={number},title={rule}::{RULES[rule]}")
        else:
            print(f"{name}:{number}: {rule}: {RULES[rule]}")
    outdated = [f"The baseline lists {count} {rule} that {name} no longer has. "
                "Run python tools/ci/check_security.py --update, and commit security_baseline.txt."
                for rule, name, count in fixed]
    for message in outdated:
        print(f"::warning title=security_baseline.txt::{message}" if os.environ.get("GITHUB_ACTIONS") else message)
    result = f"{len(new)} new risky pattern{'' if len(new) == 1 else 's'} found."
    print(result)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
            summary.write(f"### DM patterns\n{result}\n")
            for rule, name, number in new:
                summary.write(f"- `{name}:{number}` {rule}: {RULES[rule]}\n")
            if new:
                summary.write("\nIf a line is fine as it is, say why on it: `// scan-ok: <reason>`\n")
            for message in outdated:
                summary.write(f"- {message}\n")
    return 1 if new and args.fail_on_new else 0


if __name__ == "__main__":
    sys.exit(main())
