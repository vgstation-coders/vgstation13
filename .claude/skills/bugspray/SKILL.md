---
name: bugspray
description: Burn down the vgstation13 issue backlog. Triages the oldest open issues, keeps only clearly-defined objective bugs, groups related ones into batches, and runs parallel worker agents that reproduce each bug in a live world before fixing it in their own worktree. Opens one PR per batch, and comments on bugs that no longer reproduce, after the user approves.
argument-hint: "<parallel-agents> <max-issues> [focus area]"
disable-model-invocation: true
---

# /bugspray

You are the orchestrator. You pick, triage and batch issues. `bugspray-worker` agents fix
the batches in parallel, and you review their work and ship it once the user approves.

Arguments: `$ARGUMENTS`

- First number: how many workers run at once. Default 3.
- Second number: the most issues to close in this run. Default 12.
- Any remaining text: an optional focus area, such as `chemistry`, `airlocks`, or a label
  name like `Runtime Log`.

If the arguments don't parse, ask the user. Otherwise state the values you're using.

## Ground rules

- **Nothing public happens before the approval gate in step 7.** No pushes, PRs, issue
  comments, labels or closures until then. Local work needs no approval.
- **Only clearly-defined, objective bugs get fixed.** Feature requests, discussions, balance
  and taste complaints, and subjective "bugs" are skipped, not fixed.
- **Every bug is reproduced in-game before anyone fixes it.** Workers launch the world and
  watch the bug happen first. A bug that no longer happens gets an issue comment with the
  exact reproduction steps, not a fix. Code reading and `git log` are leads, never verdicts.
- **Oldest issues first.** Newer issues join a batch only when they share its system.
- **As many issues per PR as stay atomic.** One PR covers one system (CONTRIBUTING.md), so
  related bugs share a PR and unrelated ones never do.
- Workers leave their changes uncommitted. You commit after approval.
- Follow `CLAUDE.md` throughout: PR template, `:cl:` changelog, CI fails on warnings.

The triage cache (`.claude/skills/bugspray/scripts/candidates.py`) remembers every verdict
in the git directory. Repeated runs therefore move further into the backlog instead of
re-reading the same issues.

## 1. Preflight

1. Run `gh auth status`.
2. The **upstream remote** is the one whose URL contains `vgstation-coders/vgstation13`
   (`git remote -v`). Run `git fetch <upstream> Bleeding-Edge` and set
   `BASE=$(git rev-parse <upstream>/Bleeding-Edge)`.
3. The **push remote** is the user's fork: a remote whose URL isn't upstream. Branches are
   never pushed to upstream, even when the user has push access (see `CLAUDE.md`). If there
   is no fork remote, ask at step 7 whether to create one with `gh repo fork --remote`.
4. Workers must be able to compile and run a world. Confirm `dm.exe` exists (Windows:
   `C:\Program Files (x86)\BYOND\bin`) or `DreamMaker` is on `PATH`, and that
   `auxtools version` prints 4.x for a BYOND build it supports (see the live-debug guide,
   `.claude/skills/live-debug/SKILL.md`). Without both, no bug can be reproduced, so stop
   and tell the user.
5. Start the shared test baseline **in the background** while you triage:
   `python tools/headless_test.py --ref <BASE> --json <git-common-dir>/bugspray/baseline-<BASE:10>.json`
   (`git rev-parse --path-format=absolute --git-common-dir`). Reuse the file if it already
   exists for this BASE. Workers compare against it rather than each building a control.

## 2. Gather candidates

```sh
python .claude/skills/bugspray/scripts/candidates.py list --limit 40 [--focus "<keywords>"] [--label "<label>"]
```

This prints the oldest open issues that have no linked PR, no assignee, no non-bug label,
and no recorded verdict, each compacted to a few lines with its latest comments. For a focus
area, use `--label` when it names a label exactly and `--focus` with one to three keywords
otherwise. Recording verdicts (step 3) moves the window forward, so call `list` again until
you have accepted the maximum number of bugs or have looked at about 300 issues.

## 3. Triage

You triage. Workers don't. **Accept** an issue only when all of these hold:

1. **Objective.** The behaviour is wrong by an unambiguous standard, for example:
   - a runtime error, crash or hang
   - an interaction that is broken or unusable
   - an object that doesn't do what its own description or code intends
   - inconsistency with an identical sibling mechanic
   - wrong text or grammar in a game message
   - an exploit with an obviously unintended cause
2. **Clearly defined.** You can state the expected behaviour in one sentence, and the report
   names enough (object, message, steps) to find the code.
3. **Fixable by a focused code change.** It doesn't need a redesign, a new sprite or sound,
   or a workaround for a BYOND engine limit.
4. **Not disputed.** No maintainer comment calls it intended or won't-fix, and it isn't a
   balance or taste complaint.
5. **Still applicable.** A quick Grep finds the object, proc or message. If the content is
   gone, the issue is obsolete.

Map bugs qualify only as small, objective fixes (a missing APC, a broken pipe run) on a map
still in rotation.

For an in-game web report, `git log --oneline <revision>..<BASE> -- <paths>` shows what
changed since the report. Pass any likely fixing commit to the worker as a lead, but still
accept the issue: only a worker's in-game reproduction can decide that the bug is gone.

Record **every** verdict as you go, many per call:

```sh
python .claude/skills/bugspray/scripts/candidates.py record 4002:too-big:"turf naming needs material rework" 7303:not-objective:"sound taste" 9926:accepted
```

The verdicts are `accepted`, `not-objective`, `feature`, `unclear`, `obsolete`,
`not-reproducible`, `unverified`, `too-big`, `engine`, `pr-opened` and `failed`
(`candidates.py record -h` lists them). Keep a one-line reason for each issue; the final report uses them.

## 4. Batch

1. Locate each accepted issue's code (Grep or LSP) and group the issues by system, for
   example "airlocks and doors", "chem dispensers", "surgery", "PDA apps".
2. Fill out the batches. Seed them with the oldest accepted bugs, then look for newer bugs in
   the same systems (`candidates.py list --focus "<system keyword>" --limit 15`) and triage
   them the same way.
3. Aim for 2 to 6 issues per batch. A single old issue with no relatives is fine. Keep the
   total at or under the maximum.
4. Name each branch `bugspray/<system>-<oldest issue number>`, for example
   `bugspray/airlocks-9926`.
5. Show the user the batch plan as a short table, then carry on. This step needs no approval.

## 5. Dispatch workers

Spawn one `bugspray-worker` per batch with the Agent tool (`subagent_type: "bugspray-worker"`,
`isolation: "worktree"`), at most the requested number at once, all in one message. Launch
the next batch each time one finishes. Don't do the workers' fixing yourself while they run.

Give each worker everything it needs. It knows nothing about this conversation. Pass the
tooling paths from **your** checkout: the worker's base commit may predate
`tools/headless_test.py` and the live-debug guide. The test runner works on whichever
checkout it is run from. Give each running worker its own world port (45117, 45118, ...)
so their worlds don't collide.

```
Batch: bugspray/<system>-<n>
Base commit: <BASE> (upstream Bleeding-Edge; upstream remote is <name>)
Test runner: <absolute path to tools/headless_test.py in your checkout>
Test baseline: <absolute path to baseline json>
Live-debug guide: <absolute path to .claude/skills/live-debug/SKILL.md in your checkout>
World port: <unique port>
Reproduce every issue in a live world before changing any code.
Issues, oldest first:
- #<n> <title>: <one-line bug and expected behaviour>. Suspected code: <paths>. <triage notes, e.g. "commit abc123 may have fixed it">
- ...
```

## 6. Review the results

For each worker report:

- **Check the reproductions.** Every `fixed` issue needs a reproduction before the fix and
  the same steps passing after it. Every `not-reproducible` issue needs numbered steps that
  follow the report, evidence that the relevant code ran, and the observed result. Steps
  that skip what the report describes, or never reached the code, are not enough: send the
  issue back, or record it as `unverified`.
- **Inspect the diff.** Run `git -C <worktree> status --short` and
  `git -C <worktree> diff --stat`, then read the diff. Reject unrelated changes, leftover
  debug code, any `__compile_options.dm` edit, and changes outside the batch's system.
- **Check verification.** The worker must report a clean compile (0 errors, 0 warnings),
  clean dreamchecker and `auxtools check`, and no new headless test failures against the
  baseline. If any of that is missing or failing, send it back with SendMessage to the same
  worker (it keeps its context), or drop the issue.
- **Record the rest.** Issues the worker found not reproducible, couldn't verify, found not
  a bug, or couldn't fix get verdicts: `not-reproducible`, `unverified`, `not-objective`, or
  `failed` with the reason. Keep each `not-reproducible` worker's steps: step 8 posts them.
- Drop any batch whose diff ends up empty.

## 7. Approval gate

Show one table: batch, branch, issues fixed, other outcomes, files touched, and test results.
Below it, list the not-reproducible issues with a short summary of each reproduction, the
unverified issues with what blocked them, and the triage counts by verdict. Then ask the
user (AskUserQuestion):

- which batches to push and open PRs for (all, or a selection)
- whether to post the not-reproducible comments (step 8, item 5), and whether to also close
  those issues
- whether to create a fork with `gh repo fork --remote`, if step 1 found no fork remote

Do nothing in step 8 without that answer.

## 8. Ship the approved batches

In each approved batch's worktree:

1. **Commit.** `git add <the batch's files>` (never `-A`), then commit with
   `Fix <system> bugs (#a, #b, #c)` and a body with one line per fix.
2. **Push to the fork.** `git push -u <push-remote> HEAD:<branch>`. Never push to the
   upstream remote.
3. **Open the PR.** Write the body to a file, following `.github/PULL_REQUEST_TEMPLATE.md`:

   ```
   [bugfix]

   ## What this does
   Fixes <N> bugs in <system>:
   - <what was wrong and what changed>. Closes #a
   - ...

   ## Why it's good
   These are objective bugs from the issue backlog. Each fix restores the behaviour its issue expected.

   ## How it was tested
   - Compiled with 0 errors and 0 warnings; dreamchecker and `auxtools check` are clean.
   - `tools/headless_test.py`: <P>/<T> unit tests pass, no new failures against Bleeding-Edge <BASE:10>.
   - <per-issue evidence from the worker: live auxtools repro, new unit test, code trace>

   ## Changelog
   :cl:
    * bugfix: <one line per fix, written for players>
   ```

   Then open it as a cross-repo PR from the fork:
   `gh pr create --repo vgstation-coders/vgstation13 --base Bleeding-Edge --head <fork-owner>:<branch> --title "<title>" --body-file <file>`.
   If that fails with a GraphQL or Projects error, use
   `gh api repos/vgstation-coders/vgstation13/pulls -f title="<title>" -f head=<fork-owner>:<branch> -f base=Bleeding-Edge -F body=@<file>`.
4. **Record outcomes.** `record <n>:pr-opened:"#<pr>"` for every issue in the PR.
5. **Comment on not-reproducible issues**, only if approved. For each one, write the body to
   a file and run
   `gh issue comment <n> --repo vgstation-coders/vgstation13 --body-file <file>`:

   ```
   I tried to reproduce this on current `Bleeding-Edge` (<BASE:10>) and the bug no longer happens.

   **Reproduction steps** (local server, map <map>, BYOND <version>):
   1. <step from the worker's report>
   2. ...

   **Expected:** <what the report expected>
   **Observed:** <what happened, which matches the expected behaviour>

   <If the worker found it: This appears to have been fixed by <commit or PR>.>

   I believe this bug report is no longer valid. If you can still reproduce it, please reply with the steps.
   ```

   Write the steps for a human reader: say what each eval did in game terms ("spawned a
   welder next to a closed airlock and called `attackby` with it as a human"), and keep
   the raw snippets short. Then, only if closing was approved, run
   `gh issue close <n> --repo vgstation-coders/vgstation13 --reason "not planned"`.

## 9. Report

Finish with:

- the PR links and the issues each one closes
- the issues commented on as not reproducible, with links to the comments, and which were
  closed
- the unverified issues, which still need a human to reproduce them
- triage counts by verdict
- any issues dropped, and why
- the worktree paths left behind, with `git worktree remove <path>` for cleaning each one up
  once its PR merges

If the run is interrupted, running it again picks up where it left off. Issues still marked
`accepted` are offered for triage again.
