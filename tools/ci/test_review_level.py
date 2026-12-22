#!/usr/bin/env python3
"""Tests review_level.py and .github/CODEOWNERS, without network access.

Run it from the repository root: python3 tools/ci/test_review_level.py
"""
import contextlib
import io
import json
import os
import re
import subprocess
import tempfile
import unittest
import urllib.error
from unittest import mock

import review_level
from review_level import CODEOWNERS, TEMPLATE

OWNERS = "/code/world.dm @Owner @Other\n/code/modules/migrations/ @Owner @Other\n"
WRITERS = {"Owner", "Other", "Writer", "Author"}
QUEUE_REF = "refs/heads/gh-readonly-queue/Bleeding-Edge/pr-7-" + "a" * 40


def changed(filename, patch="@@ -1 +1 @@\n-old\n+new", **extra):
    return {"filename": filename, "status": "modified", "sha": "blob", "patch": patch, **extra}


def review(login, state="APPROVED", commit="head", kind="User"):
    return {"user": {"login": login, "type": kind}, "state": state, "commit_id": commit}


class FakeGitHub:
    """Pull request 7, by Author."""

    def __init__(self, files=(), reviews=(), body="", labels=(), earlier=None, changed_files=None):
        self._files, self._reviews, self._earlier = list(files), list(reviews), earlier or {}
        self._pull = {
            "user": {"login": "Author"}, "body": body, "labels": [{"name": label} for label in labels],
            "head": {"sha": "head"}, "changed_files": len(self._files) if changed_files is None else changed_files,
            "base": {"sha": "base", "ref": "Bleeding-Edge", "repo": {"full_name": "vgstation-coders/vgstation13"}},
        }

    def pull(self, number):
        assert number == 7
        return self._pull

    def files(self, number):
        return self._files

    def reviews(self, number):
        return self._reviews

    def files_at(self, base, commit):
        if commit not in self._earlier:
            raise urllib.error.HTTPError("", 404, "Not Found", None, None)
        return self._earlier[commit]

    def text(self, path, branch):
        assert (path, branch) == (CODEOWNERS, "Bleeding-Edge")
        return OWNERS

    def can_write(self, login):
        return login in WRITERS


def run(github, event="pull_request", enforce="false"):
    """The summary, and whether the check fails."""
    payload = {"merge_group": {"head_ref": QUEUE_REF}} if event == "merge_group" else {"pull_request": {"number": 7}}
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "event.json")
        with open(path, "w", encoding="utf-8") as file:
            json.dump(payload, file)
        env = {"GITHUB_EVENT_NAME": event, "GITHUB_EVENT_PATH": path, "ENFORCE": enforce, "GITHUB_ACTIONS": "true"}
        output = io.StringIO()
        with mock.patch.dict(os.environ, env), mock.patch.object(review_level, "GitHub", lambda *_: github), \
                mock.patch("sys.argv", ["review_level.py"]), contextlib.redirect_stdout(output):
            os.environ.pop("GITHUB_STEP_SUMMARY", None)
            failed = review_level.main()
    return output.getvalue(), failed


class Repository(unittest.TestCase):
    """The files in the repository that the check relies on."""

    @classmethod
    def setUpClass(cls):
        with open(CODEOWNERS, encoding="utf-8") as file:
            cls.rules = review_level.parse_codeowners(file.read())

    def test_every_pattern_matches_a_file(self):
        tree = subprocess.run(["git", "ls-tree", "-r", "-z", "--name-only", "--full-tree", "HEAD"],
                              capture_output=True, check=True, encoding="utf-8").stdout.split("\0")
        for pattern, regex, _ in self.rules:
            with self.subTest(pattern):
                self.assertTrue(any(map(regex.match, tree)), f"{CODEOWNERS}: {pattern} matches nothing. Was it moved?")

    def test_every_line_has_people_as_owners(self):
        for pattern, _, owners in self.rules:
            with self.subTest(pattern):
                self.assertTrue(owners)
                self.assertFalse([owner for owner in owners if not re.fullmatch(r"[A-Za-z0-9-]+", owner)],
                                 "The check can't tell who is in a team")

    def test_the_check_is_protected_from_itself(self):
        for path in (CODEOWNERS, TEMPLATE, ".github/workflows/review_level.yml", "tools/ci/review_level.py"):
            self.assertTrue(review_level.owners_of(path, self.rules), path)

    def test_same_changelog_format_as_the_generator(self):
        with open("tools/changelog/gen_cl.py", encoding="utf-8") as file:
            generator = file.read()
        for name, regex in (("HEADER_RE", review_level.HEADER_RE), ("ENTRY_RE", review_level.ENTRY_RE)):
            self.assertIn(f'{name} = re.compile(r"{regex.pattern}"', generator)

    def test_the_untouched_template_has_no_changelog(self):
        with open(TEMPLATE, encoding="utf-8") as file:
            template = file.read()
        self.assertEqual(review_level.changelog_types("", ""), set())
        self.assertGreater(len(review_level.changelog_types(template, "")), 5)
        self.assertEqual(review_level.changelog_types(template.replace("\n", "\r\n"), template), set())
        self.assertEqual(review_level.changelog_types(template + "\n * tweak: Doors are red.", template), {"tweak"})


class Patterns(unittest.TestCase):
    def owners(self, text, path):
        return review_level.owners_of(path, review_level.parse_codeowners(text))

    def test_files_and_folders(self):
        self.assertEqual(self.owners("/code/world.dm @A", "code/world.dm"), ["A"])
        self.assertEqual(self.owners("/code/world.dm @A", "code/world.dmi"), [])
        self.assertEqual(self.owners("/code/world.dm @A", "old/code/world.dm"), [])
        self.assertEqual(self.owners("/tools/ci/ @A", "tools/ci/deep/file"), ["A"])
        self.assertEqual(self.owners("/tools/ci/ @A", "tools/cinema/file"), [])

    def test_star_stays_within_one_name(self):
        self.assertEqual(self.owners("/admin/ban*.dm @A", "admin/banjob.dm"), ["A"])
        self.assertEqual(self.owners("/admin/ban*.dm @A", "admin/banned/job.dm"), [])
        self.assertEqual(self.owners("/admin/DB*/ @A", "admin/DB ban/functions.dm"), ["A"])

    def test_last_match_wins_and_comments_are_ignored(self):
        self.assertEqual(self.owners("# /a/ @X\n/a/ @A\n/a/b @B @C # why\n", "a/b"), ["B", "C"])
        self.assertEqual(self.owners("/a/ @A\n/a/b\n", "a/b"), [])

    def test_unknown_patterns_are_refused(self):
        for pattern in ("*.dm", "code/", "/code/**/x", "/a[bc]", "!/a", "/a\\ b"):
            with self.subTest(pattern), self.assertRaises(ValueError):
                review_level.parse_codeowners(pattern + " @A")


class Levels(unittest.TestCase):
    def level(self, files=(), body="", labels=(), **extra):
        pull = FakeGitHub(files, body=body, labels=labels, **extra).pull(7)
        return review_level.review_level(pull, list(files), review_level.parse_codeowners(OWNERS), ":cl:\n * rscadd: Added new thing.\n")[0]

    def test_changelog(self):
        self.assertEqual(self.level(body=None), 1)
        self.assertEqual(self.level(body=":cl:\r\n * bugfix: Doors open.\r\n * spellcheck: Typo.\r\n"), 1)
        self.assertEqual(self.level(body=":cl:\r\n * bugfix: Doors open.\r\n * tweak: Doors are red.\r\n"), 2)
        self.assertEqual(self.level(body="🆑\n- rscadd: Added a door.\n"), 2)

    def test_what_is_not_a_changelog_entry(self):
        self.assertEqual(self.level(body="* tweak: before the changelog\n:cl:\n"), 1)
        self.assertEqual(self.level(body=":cl:\n<!--\n * tweak: hidden\n-->\n"), 1)
        self.assertEqual(self.level(body="<!-- never closed\n:cl:\n * tweak: hidden\n"), 1)
        self.assertEqual(self.level(body=":cl:\n * rscadd: Added new thing.\n"), 1)

    def test_high_risk_files(self):
        self.assertEqual(self.level([changed("code/world.dm")]), 3)
        self.assertEqual(self.level([changed("code/worlds.dm")]), 1)
        self.assertEqual(self.level([changed("code/moved.dm", previous_filename="code/world.dm")]), 3)
        self.assertEqual(self.level([changed("code/a.dm")], changed_files=3001), 3)

    def test_labels_only_raise(self):
        self.assertEqual(self.level(labels=["Review level 2", "Balance"]), 2)
        self.assertEqual(self.level(labels=["Review level 2", "Review level 3"]), 3)
        self.assertEqual(self.level([changed("code/world.dm")], labels=["Review level 2"]), 3)


class Approvals(unittest.TestCase):
    PLAYER = ":cl:\n * tweak: Doors are red.\n"
    RISKY = (changed("code/world.dm"), changed("code/door.dm"))

    def assertNeeded(self, needed, github):
        text, _ = run(github)
        self.assertEqual("Still needed:** nothing" not in text, needed, text)
        return text

    def test_level_1_needs_nobody(self):
        self.assertNeeded(False, FakeGitHub([changed("code/door.dm")]))

    def test_who_counts_at_level_2(self):
        for reviews, needed in (
            ([], True),
            ([review("Writer")], False),
            ([review("Author")], True),
            ([review("Triager")], True),
            ([review("Writer", kind="Bot")], True),
            ([review("Writer", "COMMENTED")], True),
            ([review("Writer"), review("Writer", "COMMENTED")], False),
            ([review("Writer"), review("Writer", "CHANGES_REQUESTED")], True),
            ([review("Writer", "DISMISSED")], True),
            ([{**review("Writer"), "user": None}], True),
            ([review("Writer", commit="earlier")], False),
        ):
            with self.subTest(reviews):
                self.assertNeeded(needed, FakeGitHub(reviews=reviews, body=self.PLAYER))

    def test_level_3_needs_an_owner(self):
        self.assertNeeded(True, FakeGitHub(self.RISKY, [review("Writer")]))
        self.assertNeeded(False, FakeGitHub(self.RISKY, [review("Owner")]))
        self.assertNeeded(True, FakeGitHub(labels=["Review level 3"], reviews=[review("Writer")]))
        self.assertNeeded(False, FakeGitHub(labels=["Review level 3"], reviews=[review("Owner")]))

    def test_level_3_approval_lasts_until_the_risky_files_change(self):
        moved = changed("code/world.dm", "@@ -90 +90 @@\n nearby\n-old\n+new")
        for earlier, needed in (
            ([moved], False),  # Bleeding-Edge was merged in, or only code/door.dm changed.
            ([changed("code/world.dm", "@@ -1 +1 @@\n-old\n+other")], True),
            ([changed("code/door.dm")], True),
        ):
            with self.subTest(earlier):
                text = self.assertNeeded(needed, FakeGitHub(self.RISKY, [review("Owner", commit="then")], earlier={"then": earlier}))
                self.assertEqual("Owner approved it, but `code/world.dm` changed after that" in text, needed)
        self.assertNeeded(True, FakeGitHub(self.RISKY, [review("Owner", commit="gone after a force push")]))

    def test_binary_files_are_compared_by_content(self):
        for blob, needed in (("blob", False), ("other", True)):
            github = FakeGitHub([changed("code/modules/migrations/a", None)], [review("Owner", commit="then")],
                                earlier={"then": [changed("code/modules/migrations/a", None, sha=blob)]})
            self.assertNeeded(needed, github)


class Events(unittest.TestCase):
    def test_only_an_enforcing_merge_queue_fails(self):
        for event in ("pull_request", "pull_request_review", "merge_group"):
            for enforce in ("false", "true"):
                with self.subTest(event=event, enforce=enforce):
                    self.assertEqual(run(FakeGitHub([changed("code/world.dm")]), event, enforce)[1], (event, enforce) == ("merge_group", "true"))
        self.assertFalse(run(FakeGitHub([changed("code/world.dm")], [review("Owner")]), "merge_group", "true")[1])

    def test_untrusted_text_stays_inline(self):
        path = "code/modules/migrations/`\n::error::<b>@Owner"
        text, _ = run(FakeGitHub([changed(path)]))
        self.assertIn("`code/modules/migrations/????error???b?@Owner`", text)
        self.assertEqual([line[:9] for line in text.splitlines() if line.startswith("::")], ["::notice "])


if __name__ == "__main__":
    unittest.main()
