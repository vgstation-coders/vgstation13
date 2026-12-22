#!/usr/bin/env python3
"""Says how much human review a pull request needs, and whether it has had it.

The levels are the ones in "Review levels" in CONTRIBUTING.md:

  1 Contained: nothing players would notice, so passing CI is enough.
  2 Player-facing: the changelog has more than bug and spelling fixes. Someone else with write access approves it.
  3 High-risk: it changes a file listed in .github/CODEOWNERS. An owner of that file, other than the author, approves it.

A label (LABELS below) can raise the level, but nothing lowers it.

.github/workflows/review_level.yml runs this. To try it on any pull request:
GH_TOKEN=$(gh auth token) python3 tools/ci/review_level.py 39986

Everything read from the pull request is untrusted: it's only compared or printed, through code() if it isn't a login.
"""
import base64
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

NAMES = {1: "contained", 2: "player-facing", 3: "high-risk"}
LABELS = {"Review level 2": 2, "Review level 3": 3}

# The same as in tools/changelog/gen_cl.py, which test_review_level.py checks.
HEADER_RE = re.compile(r"(?::cl:|🆑)\s*\r?\n(.+)$", re.DOTALL)
ENTRY_RE = re.compile(r"^\s*[*-]?\s*(bugfix|wip|tweak|soundadd|sounddel|rscadd|rscdel|imageadd|imagedel|spellcheck|experiment|tgs):\s*(\S[^\n\r]+)\r?$", re.MULTILINE)
FIX_TYPES = {"bugfix", "spellcheck"}

COMMENT_RE = re.compile(r"<!--.*?(?:-->|\Z)", re.DOTALL)
# A pull request that changes these without a changelog gets a reminder to add one if players would notice.
GAME_FOLDERS = ("__DEFINES/", "code/", "goon/", "html/", "icons/", "interface/", "maps/", "nano/", "sound/", "tgui/")
UNIT_TESTS = "code/modules/unit_tests/"

CODEOWNERS = ".github/CODEOWNERS"
TEMPLATE = ".github/PULL_REQUEST_TEMPLATE.md"
# A merge queue branch, named by GitHub after the pull request it adds.
QUEUE_REF_RE = re.compile(r"refs/heads/gh-readonly-queue/.+/pr-(\d+)-[0-9a-f]{40}")


class GitHub:
    """Read-only access to one repository through GitHub's REST API."""

    def __init__(self, repository, token):
        self.url = f"{os.environ.get('GITHUB_API_URL', 'https://api.github.com')}/repos/{repository}/"
        self.headers = {"Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}
        if token:
            self.headers["Authorization"] = f"Bearer {token}"

    def get(self, path, tries=3):
        try:
            with urllib.request.urlopen(urllib.request.Request(self.url + path, headers=self.headers), timeout=30) as response:
                return json.load(response)
        except OSError as error:
            # An HTTPError below 500 is an answer, not a hiccup.
            if tries == 1 or getattr(error, "code", 500) < 500:
                raise
        time.sleep(5)
        return self.get(path, tries - 1)

    def get_all(self, path):
        items, page = [], 1
        while True:
            batch = self.get(f"{path}?per_page=100&page={page}")
            items += batch
            if len(batch) < 100:
                return items
            page += 1

    def pull(self, number):
        return self.get(f"pulls/{number}")

    def files(self, number):
        return self.get_all(f"pulls/{number}/files")

    def reviews(self, number):
        return self.get_all(f"pulls/{number}/reviews")

    def files_at(self, base, commit):
        """What a pull request changed when commit was its last one."""
        return self.get(f"compare/{base}...{commit}")["files"]

    def text(self, path, branch):
        content = self.get(f"contents/{path}?ref={urllib.parse.quote(branch, safe='')}")["content"]
        return base64.b64decode(content).decode()

    def can_write(self, login):
        """author_association won't do: it says COLLABORATOR for people with only read or triage access too.
        Here they get "read", and maintainers get "write"."""
        return self.get(f"collaborators/{urllib.parse.quote(login)}/permission")["permission"] in ("admin", "write")


def parse_codeowners(text):
    """The (pattern, regex, owners) of each line of a CODEOWNERS file."""
    rules = []
    for line in text.splitlines():
        words = line.split("#")[0].split()
        if not words:
            continue
        pattern, owners = words[0], [owner.lstrip("@") for owner in words[1:]]
        if not re.fullmatch(r"/[\w./*-]+", pattern) or "**" in pattern:
            raise ValueError(f"{CODEOWNERS}: this script doesn't know patterns like {pattern}")
        regex = "[^/]*".join(re.escape(part) for part in pattern[1:].split("*"))
        rules.append((pattern, re.compile(regex if pattern.endswith("/") else regex + r"\Z"), owners))
    return rules


def owners_of(path, rules):
    for _, regex, owners in reversed(rules):
        if regex.match(path):
            return owners
    return []


def high_risk_files(files, rules):
    """The owners of each file that has any. A renamed file also counts under its old name."""
    risky = {}
    for file in files:
        owners = owners_of(file["filename"], rules) or owners_of(file.get("previous_filename", ""), rules)
        if owners:
            risky[file["filename"]] = owners
    return risky


def changelog_types(body, template):
    """The entry types in a changelog, without the examples that the pull request template comes with."""
    def entries(text):
        content = HEADER_RE.search(COMMENT_RE.sub("", text or ""))
        return {(kind, line.strip()) for kind, line in ENTRY_RE.findall(content.group(1))} if content else set()
    return {kind for kind, _ in entries(body) - entries(template)}


def review_level(pull, files, rules, template):
    """The level, why, and the owners of each high-risk file."""
    level, why = 1, []
    risky = high_risk_files(files, rules)
    types = changelog_types(pull["body"], template)

    if risky:
        level = 3
        why.append(f"It changes high-risk files, listed in {CODEOWNERS}: {listed(map(code, risky))}.")
    if len(files) < pull["changed_files"]:
        level = 3
        why.append(f"It changes {pull['changed_files']} files, more than GitHub lists, so some high-risk ones may be missing here.")
    if types - FIX_TYPES:
        level = max(level, 2)
        why.append(f"Its changelog has more than fixes: {listed(sorted(types - FIX_TYPES))}.")
    for label in pull["labels"]:
        if LABELS.get(label["name"], 0) > level:
            level = LABELS[label["name"]]
            why.append(f"It has the \"{label['name']}\" label.")

    if level == 1:
        game = any(file["filename"].startswith(GAME_FOLDERS) and not file["filename"].startswith(UNIT_TESTS) for file in files)
        if types:
            why.append("Its changelog only has fixes.")
        elif game:
            why.append("It has no changelog, so it shouldn't change anything players would notice. If it does, please add one.")
        else:
            why.append("It doesn't change the game.")
    return level, why, risky


def approvals(github, reviews, author):
    """The standing approval of each person who has write access and isn't the author. Bots don't count."""
    latest = {}
    for review in reviews:  # Oldest first. A comment leaves an earlier approval standing.
        user = review["user"]
        if user and user["type"] == "User" and user["login"] != author and review["state"] != "COMMENTED":
            latest[user["login"]] = review
    return {login: review for login, review in latest.items() if review["state"] == "APPROVED" and github.can_write(login)}


def changed_lines(file):
    """What a pull request does to a file, without the line numbers and nearby code, which merging Bleeding-Edge changes."""
    if file.get("patch"):
        return [line for line in file["patch"].split("\n") if line.startswith(("+", "-"))]
    return file["sha"]


def files_read(github, pull, files, review):
    """The files that the pull request still changes in the same way as when this review was given."""
    if review["commit_id"] == pull["head"]["sha"]:
        return {file["filename"] for file in files}
    try:
        then = github.files_at(pull["base"]["sha"], review["commit_id"])
    except urllib.error.HTTPError as error:
        if error.code != 404:
            raise
        return set()  # A force push got rid of what was reviewed.
    before = {file["filename"]: changed_lines(file) for file in then}
    return {file["filename"] for file in files if before.get(file["filename"]) == changed_lines(file)}


def still_needed(github, pull, files, level, risky, approved, rules):
    """What a pull request still needs before merging, or None.

    At level 2, an approval says the change is good for the game, which a later push rarely alters, so it stands.
    At level 3, it says that an owner read the high-risk files, so it stands until one of those changes again."""
    if level == 1 or (level == 2 and approved):
        return None
    if level == 2:
        return "an approval from someone other than the author who has write access, on whether it's good for the game"

    read = {login: files_read(github, pull, files, review) for login, review in approved.items()}
    if risky:
        unread = {path: owners for path, owners in risky.items()
                  if not any(path in read[login] for login in approved if login in owners)}
    else:
        # Raised by a label, so any owner will do.
        everyone = {login: None for _, _, owners in rules for login in owners}
        unread = {} if any(login in everyone for login in approved) else {None: list(everyone)}
    if not unread:
        return None

    owners = {login: None for logins in unread.values() for login in logins if login != pull["user"]["login"]}
    earlier = [login for login in owners if login in approved]
    text = "an approval from a code owner other than the author, who has read the high-risk files"
    text += f" ({listed([login for login in owners if github.can_write(login)], 'or', 20)})"
    if earlier:
        text += f". {listed(earlier)} approved it, but {listed(map(code, unread))} changed after that"
    return text


def code(text):
    """Untrusted text as inline code, with nothing in it that Markdown or a workflow log would act on."""
    return "`" + re.sub(r"[^\w ./+@()\[\]{}'=,-]", "?", text)[:150] + "`"


def listed(items, word="and", most=8):
    items = list(items)
    if len(items) > most:
        items = items[:most] + [f"{len(items) - most} more"]
    return f" {word} ".join(filter(None, [", ".join(items[:-1]), items[-1]]))


def main():
    github = GitHub(os.environ.get("GITHUB_REPOSITORY", "vgstation-coders/vgstation13"), os.environ.get("GH_TOKEN"))
    in_queue = os.environ.get("GITHUB_EVENT_NAME") == "merge_group"
    if len(sys.argv) > 1:
        number = int(sys.argv[1])
    else:
        with open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8") as file:
            event = json.load(file)
        number = int(QUEUE_REF_RE.fullmatch(event["merge_group"]["head_ref"])[1]) if in_queue else event["pull_request"]["number"]

    pull = github.pull(number)
    try:
        # The base branch's list, as GitHub does, so that a pull request can't take its own files off it.
        codeowners = github.text(CODEOWNERS, pull["base"]["ref"])
    except urllib.error.HTTPError as error:
        if error.code != 404:
            raise
        with open(CODEOWNERS, encoding="utf-8") as file:
            codeowners = file.read()
    with open(TEMPLATE, encoding="utf-8") as file:
        template = file.read()

    rules, files = parse_codeowners(codeowners), github.files(number)
    level, why, risky = review_level(pull, files, rules, template)
    approved = approvals(github, github.reviews(number), pull["user"]["login"])
    needed = still_needed(github, pull, files, level, risky, approved, rules)
    enforced = os.environ.get("ENFORCE") == "true"

    lines = [f"### Review level {level} of 3: {NAMES[level]}", ""]
    lines += [f"- **Why:** {reason}" for reason in why]
    if level > 1:
        lines.append(f"- **Approved by:** {listed(approved) if approved else 'nobody with write access yet'}")
    lines.append(f"- **Still needed:** {needed or ('nothing' if level > 1 else 'nothing, once CI passes')}.")
    if needed:
        lines.append(f"- {'The merge queue refuses it until then.' if enforced else 'This is only a reminder: it does not block merging.'}")
    lines += ["", f"The levels are explained in [CONTRIBUTING.md](https://github.com/{pull['base']['repo']['full_name']}/blob/"
              f"{pull['base']['ref']}/CONTRIBUTING.md#review-levels)."]
    print("\n".join(lines))
    if "GITHUB_STEP_SUMMARY" in os.environ:
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
            print("\n".join(lines), file=summary)

    refused = bool(needed and enforced and in_queue)
    if "GITHUB_ACTIONS" in os.environ:
        print(f"::{'error' if refused else 'notice'} title=Review level {level} ({NAMES[level]})::Still needed: {needed or 'nothing'}.")
    return refused


if __name__ == "__main__":
    sys.exit(main())
