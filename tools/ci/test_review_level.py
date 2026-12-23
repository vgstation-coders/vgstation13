#!/usr/bin/env python3
"""Tests review_level.py, without network access.

Run it from the repository root: python3 tools/ci/test_review_level.py
"""
import contextlib
import io
import json
import os
import subprocess
import tempfile
import unittest
import urllib.error
from unittest import mock

import review_level
from review_level import HIGH_RISK, TEMPLATE

WRITERS = {"Other", "Writer", "Author"}
QUEUE_REF = "refs/heads/gh-readonly-queue/Bleeding-Edge/pr-7-" + "a" * 40


def changed(filename, patch="@@ -1 +1 @@\n-old\n+new", **extra):
    return {"filename": filename, "status": "modified", "sha": "blob", "patch": patch, **extra}


def review(login, state="APPROVED", commit="head", kind="User"):
    return {"user": {"login": login, "type": kind}, "state": state, "commit_id": commit}


class FakeGitHub:
    """Pull request 7, by Author."""

    def __init__(self, files=(), reviews=(), body="", labels=(), earlier=None, changed_files=None, queued_by="Writer"):
        self._files, self._reviews, self._earlier = list(files), list(reviews), earlier or {}
        self._queued_by = queued_by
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

    def queued_by(self, number):
        return self._queued_by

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

    def test_every_high_risk_path_matches_a_file(self):
        tree = subprocess.run(["git", "ls-tree", "-r", "-z", "--name-only", "--full-tree", "HEAD"],
                              capture_output=True, check=True, encoding="utf-8").stdout.split("\0")
        for start in HIGH_RISK:
            with self.subTest(start):
                self.assertTrue(any(path.startswith(start) for path in tree), f"{start} matches nothing. Was it moved?")

    def test_the_check_is_high_risk_itself(self):
        for path in (TEMPLATE, ".github/workflows/review_level.yml", "tools/ci/review_level.py"):
            self.assertTrue(path.startswith(HIGH_RISK), path)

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


class Levels(unittest.TestCase):
    def level(self, files=(), body="", labels=(), **extra):
        pull = FakeGitHub(files, body=body, labels=labels, **extra).pull(7)
        return review_level.review_level(pull, list(files), ":cl:\n * rscadd: Added new thing.\n")[0]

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
        self.assertEqual(self.level([changed("old/code/world.dm")]), 1)
        self.assertEqual(self.level([changed("code/modules/admin/DB ban/new.dm")]), 3)
        self.assertEqual(self.level([changed("code/moved.dm", previous_filename="code/world.dm")]), 3)
        self.assertEqual(self.level([changed("code/a.dm")], changed_files=3001), 3)

    def test_high_risk_code(self):
        def level(line, filename="code/door.dm"):
            return self.level([changed(filename, f"@@ -1,2 +1,2 @@\n nearby\n{line}")])
        for line in (
            "+/obj/door/Topic(href, href_list)",
            "+\tvar/obj/O = locate(href_list[\"door\"])",
            "+/obj/door/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)",
            "+\tvar/width = text2num(params[\"width\"])",
            "+\tif(!check_rights(R_ADMIN))",
            "+\tif(!check_rights(needed))",
            "-\tif(usr.client.holder.rights & R_SERVER)",
        ):
            with self.subTest(line):
                self.assertEqual(level(line), 3)
                self.assertEqual(level(line, "maps/door.dm"), 3)
                self.assertEqual(level(line, "tgui/door.tsx"), 1)
                self.assertEqual(level(line, "code/modules/unit_tests/door.dm"), 1)
                self.assertEqual(level(" " + line[1:]), 1)  # Nearby code that isn't changed.
        for line in ("+\tvar/R_value", "+\tvar/list/params = list()", "+#define R_IDEAL_GAS_EQUATION 8.314", "+\tIsTopic()"):
            with self.subTest(line):
                self.assertEqual(level(line), 1)

    def test_code_that_github_leaves_out(self):
        self.assertEqual(self.level([changed("code/door.dm", None)]), 3)
        self.assertEqual(self.level([changed("code/door.dm", None, status="renamed")]), 1)
        self.assertEqual(self.level([changed("icons/door.dmi", None)]), 1)

    def test_high_risk_files_are_listed_once(self):
        both = "@@ -1 +1 @@\n+\tif(href_list[\"a\"] && check_rights(R_ADMIN))"
        files = [changed("code/world.dm", both), changed("code/door.dm", both), changed("code/wall.dm")]
        _, why, risky = review_level.review_level(FakeGitHub(files).pull(7), files, "")
        self.assertEqual(risky, ["code/world.dm", "code/door.dm"])
        self.assertEqual(len(why), 3)

    def test_labels_only_raise(self):
        self.assertEqual(self.level(labels=["Review level 2", "Balance"]), 2)
        self.assertEqual(self.level(labels=["Review level 2", "Review level 3"]), 3)
        self.assertEqual(self.level([changed("code/world.dm")], labels=["Review level 2"]), 3)


class Reviews(unittest.TestCase):
    PLAYER = ":cl:\n * tweak: Doors are red.\n"
    RISKY = (changed("code/world.dm"), changed("code/door.dm"))

    def assertNeeded(self, needed, github):
        text, _ = run(github)
        self.assertEqual("Still needed:** nothing" not in text, needed, text)
        return text

    def test_level_1_needs_nobody(self):
        self.assertNeeded(False, FakeGitHub([changed("code/door.dm")]))

    def test_who_counts(self):
        # Whether each still needs something at level 2, where any review will do, and at level 3, where it's an approval.
        for reviews, level_2, level_3 in (
            ([], True, True),
            ([review("Writer")], False, False),
            ([review("Author")], True, True),
            ([review("Triager")], True, True),
            ([review("Writer", kind="Bot")], True, True),
            ([{**review("Writer"), "user": None}], True, True),
            ([review("Writer", "COMMENTED")], False, True),
            ([review("Writer", "CHANGES_REQUESTED")], False, True),
            ([review("Writer", "DISMISSED")], True, True),
            ([review("Writer"), review("Writer", "COMMENTED")], False, False),
            ([review("Writer"), review("Writer", "CHANGES_REQUESTED")], False, True),
            ([review("Writer"), review("Writer", "DISMISSED")], True, True),
            ([review("Writer", "DISMISSED"), review("Writer", "COMMENTED")], False, True),
            ([review("Writer", "CHANGES_REQUESTED"), review("Other")], False, False),
        ):
            with self.subTest(reviews):
                self.assertNeeded(level_2, FakeGitHub(reviews=reviews, body=self.PLAYER))
                self.assertNeeded(level_3, FakeGitHub(self.RISKY, reviews))
                self.assertNeeded(level_3, FakeGitHub(reviews=reviews, labels=["Review level 3"]))

    def test_level_2_review_outlasts_a_push(self):
        self.assertNeeded(False, FakeGitHub(reviews=[review("Writer", commit="earlier")], body=self.PLAYER))

    def test_reviews_are_listed(self):
        text, _ = run(FakeGitHub(self.RISKY, [review("Writer", "CHANGES_REQUESTED"), review("Other"), review("Triager")]))
        self.assertIn("Reviewed by:** Writer (asked for changes) and Other (approved)\n", text)

    def test_level_3_approval_lasts_until_the_risky_files_change(self):
        moved = changed("code/world.dm", "@@ -90 +90 @@\n nearby\n-old\n+new")
        for earlier, needed in (
            ([moved], False),  # Bleeding-Edge was merged in, or only code/door.dm changed.
            ([changed("code/world.dm", "@@ -1 +1 @@\n-old\n+other")], True),
            ([changed("code/door.dm")], True),
        ):
            with self.subTest(earlier):
                text = self.assertNeeded(needed, FakeGitHub(self.RISKY, [review("Writer", commit="then")], earlier={"then": earlier}))
                self.assertEqual("Writer approved it, but not `code/world.dm` as it is now" in text, needed)
        self.assertNeeded(True, FakeGitHub(self.RISKY, [review("Writer", commit="gone after a force push")]))

    def test_level_3_approval_lasts_until_the_risky_code_changes(self):
        link = "@@ -1 +1 @@\n+\tif(href_list[\"open\"])"
        for earlier, needed in ((link, False), (link + "\n+\t\topen()", True)):
            with self.subTest(earlier):
                github = FakeGitHub([changed("code/door.dm", link)], [review("Writer", commit="then")],
                                    earlier={"then": [changed("code/door.dm", earlier)]})
                self.assertNeeded(needed, github)

    def test_binary_files_are_compared_by_content(self):
        for blob, needed in (("blob", False), ("other", True)):
            github = FakeGitHub([changed("code/modules/migrations/a", None)], [review("Writer", commit="then")],
                                earlier={"then": [changed("code/modules/migrations/a", None, sha=blob)]})
            self.assertNeeded(needed, github)

    def test_queued_by_is_the_last_one(self):
        def events(*names):
            return [{"event": event, "actor": actor and {"login": actor}} for event, actor in names]
        for names, login in (
            ([], None),
            ([("labeled", "Author")], None),
            ([("added_to_merge_queue", "Author"), ("removed_from_merge_queue", "bot"), ("added_to_merge_queue", "Writer")], "Writer"),
            ([("added_to_merge_queue", None)], None),
        ):
            with self.subTest(names), mock.patch.object(review_level.GitHub, "get", return_value=events(*names)):
                self.assertEqual(review_level.GitHub("a/b", None).queued_by(7), login)


class Events(unittest.TestCase):
    PLAYER = Reviews.PLAYER
    RISKY = [changed("code/world.dm")]

    def test_only_an_enforcing_merge_queue_fails(self):
        for event in ("pull_request", "pull_request_review", "merge_group"):
            for enforce in ("false", "true"):
                with self.subTest(event=event, enforce=enforce):
                    self.assertEqual(run(FakeGitHub(self.RISKY), event, enforce)[1], (event, enforce) == ("merge_group", "true"))

    def test_what_the_merge_queue_refuses(self):
        approved, queued = [review("Writer")], {"queued_by": "Author"}
        for refused, github in (
            (False, FakeGitHub(**queued)),
            (False, FakeGitHub(body=self.PLAYER)),  # A missing review doesn't block level 2.
            (True, FakeGitHub(body=self.PLAYER, reviews=approved, **queued)),
            (True, FakeGitHub(self.RISKY)),
            (False, FakeGitHub(self.RISKY, approved)),
            (True, FakeGitHub(self.RISKY, approved, **queued)),
            (False, FakeGitHub(self.RISKY, approved, queued_by=None)),
        ):
            text, failed = run(github, "merge_group", "true")
            with self.subTest(text):
                self.assertEqual(failed, refused)
                self.assertEqual("::error " in text, refused)

    def test_untrusted_text_stays_inline(self):
        path = "code/modules/migrations/`\n::error::<b>@Writer"
        text, _ = run(FakeGitHub([changed(path)]))
        self.assertIn("`code/modules/migrations/????error???b?@Writer`", text)
        self.assertEqual([line[:9] for line in text.splitlines() if line.startswith("::")], ["::notice "])


if __name__ == "__main__":
    unittest.main()
