#!/usr/bin/env python3
"""Says what review a pull request needs before it's merged, and whether it has had it.

The levels are the ones in "Review levels" in CONTRIBUTING.md:

  1 Contained: nothing players would notice. An AI review is enough, and the author can merge it.
  2 Player-facing: the changelog has more than bug and spelling fixes. Someone else reviews it, which doesn't block
    merging, and the author doesn't merge it.
  3 High-risk: it changes a file in HIGH_RISK or code in HIGH_RISK_CODE below. Someone else has to read it and approve it
    before it's merged, and the author doesn't merge it.

"Someone else" is anyone with write access who isn't the author. A label (LABELS below) can raise the level, but nothing
lowers it.

.github/workflows/review_level.yml runs this. To try it on any pull request:
GH_TOKEN=$(gh auth token) python3 tools/ci/review_level.py 39986

Everything read from the pull request is untrusted: it's only compared or printed, through code() if it isn't a login.
"""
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
RULES = {
    1: "An AI review is enough. Anyone with write access can merge it once CI passes, including the author.",
    2: "Someone else with write access reviews it. That doesn't have to be an approval, and doesn't block merging, but the author can't be the one who merges it.",
    3: "Someone else with write access has to read it themselves and approve it before it's merged. The author can't be the one who merges it.",
}

# Where a mistake can wipe saves, hand out rights, let someone in, or take down the server or CI. Everything that starts
# with one of these counts. Keep the list short: ordinary code doesn't belong here, however important it is.
HIGH_RISK = (
    # Saves, preferences and databases
    "SQL/",
    "players2_empty.sqlite",
    "__DEFINES/preferences.dm",
    "code/controllers/subsystem/dbcore.dm",
    "code/modules/client/preferences/",
    "code/modules/migrations/",
    "code/modules/mob/new_player/preferences_setup.dm",
    # Admin rights, bans and logins
    "code/modules/admin/DB ban/",
    "code/modules/admin/IsBanned.dm",
    "code/modules/admin/NewBan.dm",
    "code/modules/admin/admin_ranks.dm",
    "code/modules/admin/ban",
    "code/modules/admin/holder2.dm",
    "code/modules/admin/newbanjob.dm",
    "code/modules/admin/permissionverbs/",
    "code/modules/client/opendream_accounts.dm",
    # What clients send to the server
    "code/controllers/subsystem/tgui.dm",
    "code/datums/browser.dm",
    "code/datums/helper_datums/topic_input.dm",
    "code/modules/admin/topic.dm",
    "code/modules/client/client_procs.dm",
    "code/modules/html_interface/href_multipart_handler.",
    "code/modules/tgui/",
    # Core of the server
    "__DEFINES/MC.dm",
    "code/controllers/mc/",
    "code/controllers/subsystem/garbage.dm",
    "code/controllers/subsystem/timer.dm",
    "code/world.dm",
    # Scripts and tools that run or update the live server
    ".tgs.yml",
    "__DEFINES/tgs",
    "code/modules/tgs/",
    "code/tgs_event_handler.dm",
    "tools/opendream_server/",
    "tools/tgs_scripts/",
    # CI and build scripts, including this one
    ".github/",
    "dependencies.sh",
    "tools/bootstrap/",
    "tools/build/",
    "tools/changelog/",
    "tools/ci/",
    "tools/travis/",
)

# DM code that's high-risk in any file, as it's spread all over the game: a mistake here lets a player do what they
# shouldn't be able to. A file counts if a line that the pull request adds or removes has one of these. Unit tests call
# such code to test it, so they don't count.
HIGH_RISK_CODE = {
    "handles what players' clients send": re.compile(r"\b(?:Topic|ui_act)\(|\bhref_list\b|\bparams\["),
    "checks admin rights": re.compile(r"\bcheck_rights\(|\bR_[A-Z]+\b"),
}

# The same as in tools/changelog/gen_cl.py, which test_review_level.py checks.
HEADER_RE = re.compile(r"(?::cl:|🆑)\s*\r?\n(.+)$", re.DOTALL)
ENTRY_RE = re.compile(r"^\s*[*-]?\s*(bugfix|wip|tweak|soundadd|sounddel|rscadd|rscdel|imageadd|imagedel|spellcheck|experiment|tgs):\s*(\S[^\n\r]+)\r?$", re.MULTILINE)
FIX_TYPES = {"bugfix", "spellcheck"}

COMMENT_RE = re.compile(r"<!--.*?(?:-->|\Z)", re.DOTALL)
# A pull request that changes these without a changelog gets a reminder to add one if players would notice.
GAME_FOLDERS = ("__DEFINES/", "code/", "goon/", "html/", "icons/", "interface/", "maps/", "nano/", "sound/", "tgui/")
UNIT_TESTS = "code/modules/unit_tests/"

TEMPLATE = ".github/PULL_REQUEST_TEMPLATE.md"
OPINIONS = {"APPROVED": "approved", "CHANGES_REQUESTED": "asked for changes", "COMMENTED": "commented"}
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

    def queued_by(self, number):
        """Who last put a pull request in the merge queue."""
        events = self.get_all(f"issues/{number}/events")
        actors = [event["actor"] for event in events if event["event"] == "added_to_merge_queue"]
        return actors[-1]["login"] if actors and actors[-1] else None

    def can_write(self, login):
        """author_association won't do: it says COLLABORATOR for people with only read or triage access too.
        Here they get "read", and maintainers get "write"."""
        return self.get(f"collaborators/{urllib.parse.quote(login)}/permission")["permission"] in ("admin", "write")


def high_risk_files(files):
    """The changed files that are high-risk. A renamed file also counts under its old name."""
    return [file["filename"] for file in files
            if file["filename"].startswith(HIGH_RISK) or file.get("previous_filename", "").startswith(HIGH_RISK)]


def changelog_types(body, template):
    """The entry types in a changelog, without the examples that the pull request template comes with."""
    def entries(text):
        content = HEADER_RE.search(COMMENT_RE.sub("", text or ""))
        return {(kind, line.strip()) for kind, line in ENTRY_RE.findall(content.group(1))} if content else set()
    return {kind for kind, _ in entries(body) - entries(template)}


def review_level(pull, files, template):
    """The level, why, and the high-risk files."""
    level, why = 1, []
    risky = high_risk_files(files)
    types = changelog_types(pull["body"], template)

    if risky:
        level = 3
        why.append(f"It changes high-risk files: {listed(map(code, risky))}.")
    dm_files = [file for file in files if file["filename"].endswith(".dm") and not file["filename"].startswith(UNIT_TESTS)]
    for what, regex in HIGH_RISK_CODE.items():
        found = [file["filename"] for file in dm_files if file.get("patch") and any(map(regex.search, changed_lines(file)))]
        if found:
            level = 3
            why.append(f"It changes code that {what}, in {listed(map(code, found))}.")
            risky += [path for path in found if path not in risky]
    # A file that's only renamed has no patch either.
    hidden = [file["filename"] for file in dm_files if not file.get("patch") and file["status"] != "renamed"]
    if hidden:
        level = 3
        why.append(f"GitHub leaves out what it changes in {listed(map(code, hidden))}, so some high-risk code may be missing here.")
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


def standing_reviews(github, reviews, author):
    """The review that counts from each person who has write access and isn't the author. Bots don't count."""
    latest = {}
    for review in reviews:  # Oldest first. A comment leaves an earlier approval or request for changes standing.
        user = review["user"]
        if not user or user["type"] != "User" or user["login"] == author:
            continue
        if review["state"] != "COMMENTED" or latest.get(user["login"], review)["state"] in ("COMMENTED", "DISMISSED"):
            latest[user["login"]] = review
    return {login: review for login, review in latest.items() if review["state"] in OPINIONS and github.can_write(login)}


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


def still_needed(github, pull, files, level, risky, reviews):
    """The review that a pull request still needs, or None. Only level 3 has to wait for it.

    At level 3, an approval says that someone read the high-risk files, so it stands until one of those changes again."""
    if level == 1 or (level == 2 and reviews):
        return None
    if level == 2:
        return "a review from someone other than the author who has write access"

    approved = {login: review for login, review in reviews.items() if review["state"] == "APPROVED"}
    read = [files_read(github, pull, files, review) for review in approved.values()] if risky else []
    unread = [path for path in risky if not any(path in paths for paths in read)]
    if approved and not unread:
        return None
    text = "an approval from someone other than the author who has write access"
    if risky:
        text += " and has read the high-risk files"
    if approved:
        text += f". {listed(approved)} approved it, but not {listed(map(code, unread))} as it is now"
    return text


def code(text):
    """Untrusted text as inline code, with nothing in it that Markdown or a workflow log would act on."""
    return "`" + re.sub(r"[^\w ./+@()\[\]{}'=,-]", "?", text)[:150] + "`"


def listed(items, most=8):
    items = list(items)
    if len(items) > most:
        items = items[:most] + [f"{len(items) - most} more"]
    return " and ".join(filter(None, [", ".join(items[:-1]), items[-1]]))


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
    author = pull["user"]["login"]
    with open(TEMPLATE, encoding="utf-8") as file:
        template = file.read()

    files = github.files(number)
    level, why, risky = review_level(pull, files, template)
    reviews = standing_reviews(github, github.reviews(number), author)
    needed = still_needed(github, pull, files, level, risky, reviews)
    self_merge = in_queue and level > 1 and github.queued_by(number) == author
    enforced = os.environ.get("ENFORCE") == "true"
    refused = enforced and in_queue and (self_merge or (level == 3 and needed is not None))

    lines = [f"### Review level {level} of 3: {NAMES[level]}", ""]
    lines += [f"- **Why:** {reason}" for reason in why]
    lines.append(f"- **What that means:** {RULES[level]}")
    if level > 1:
        opinions = [f"{login} ({OPINIONS[review['state']]})" for login, review in reviews.items()]
        lines.append(f"- **Reviewed by:** {listed(opinions) if opinions else 'nobody else with write access yet'}")
    lines.append(f"- **Still needed:** {needed or 'nothing'}.")
    if needed:
        blocks = enforced and level == 3
        lines.append(f"- {'The merge queue refuses it until then.' if blocks else 'This is only a reminder: it does not block merging.'}")
    if self_merge:
        lines.append("- **Its author put it in the merge queue.** Someone else has to do that.")
    lines += ["", f"The levels are explained in [CONTRIBUTING.md](https://github.com/{pull['base']['repo']['full_name']}/blob/"
              f"{pull['base']['ref']}/CONTRIBUTING.md#review-levels)."]
    print("\n".join(lines))
    if "GITHUB_STEP_SUMMARY" in os.environ:
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
            print("\n".join(lines), file=summary)

    if "GITHUB_ACTIONS" in os.environ:
        message = f"Still needed: {needed or 'nothing'}."
        if self_merge:
            message += " Its author put it in the merge queue, but someone else has to."
        print(f"::{'error' if refused else 'notice'} title=Review level {level} ({NAMES[level]})::{message}")
    return refused


if __name__ == "__main__":
    sys.exit(main())
