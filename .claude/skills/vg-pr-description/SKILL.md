---
name: vg-pr-description
description: Write a vgstation13 pull request title and body in a short house style, which is the four template sections at a few lines each, with testing that lists only new unit tests and auxtools checks. Use whenever drafting, opening or editing a PR on vgstation-coders/vgstation13, or when asked to shorten one. Run as /vg-pr-description for the current branch, or /vg-pr-description <PR number> to rewrite an existing PR.
argument-hint: "[PR number]"
---

# Write a vgstation13 PR description

Argument: `$ARGUMENTS`.

- **Empty**: describe the current branch against `Bleeding-Edge`, for a new PR.
- **A PR number**: rewrite that PR's title and body on `vgstation-coders/vgstation13`.

The style comes from west3436's 291 PRs before November 2026. Their bodies were about 500
characters (90% under 1,300) and their titles about 26. Later PRs ran five times longer, mostly
because of mechanism walkthroughs, tables and long testing logs. Write like the earlier ones.

## The shape

```
<optional: one image or video, or one line such as "DNM until #39310 is merged." or "Part of #39285.">

## What this does
<One to three sentences on what changes for players or admins. For several separate changes, a flat list with one line each.>

## Why it's good
<One or two sentences. For a bug fix, "Closes #N." is enough.>

## How it was tested
- Added unit tests: <each test's name and what it checks, in a few words>.
- Auxtools: <what was verified in a live world, in one or two lines or a short "Verified ..." list>.

## Changelog
:cl:
 * <tag>: <one short sentence, from the player's side>
```

### Title

Plain, under 50 characters, and says what changes, for example "Pause mobs in idle space vaults"
or "Fixes matchbox ignition". A `[bugfix]` or `[tweak]` tag in front is optional. Add nothing else.

### What this does

- Describe the effect, not the implementation. Don't walk through procs or list files or new vars.
- No sub-headings, tables or bold. Use backticks only for a type path, proc or test name that a
  reviewer needs to find.
- "Closes #N" can go here or under Why it's good.
- A follow-up or dependency gets one line ("Blocked by #39310."), not a "Not in this PR" section.
- Credit ported sprites or code in one line.

### Why it's good

Give the reason a maintainer should merge it. One number is fine ("SSmob per run went from 192 to
156 ms on Box"). A table isn't.

### How it was tested

Only two things go here, and each only if it happened:

1. **Unit tests added** by this PR. Name each one and say what it checks, in a few words. Leave
   the line out if none were added. Tests that were only changed don't count.
2. **Auxtools.** Say what was checked in a live world under auxtools. Write what was verified,
   not how the world was set up. If no auxtools check was run, leave the line out and tell the
   user so in chat.

The user adds their own human testing below these lines. So:

- Don't include compile results, the BYOND version, dreamchecker or CI results, suite pass counts,
  baseline failures, lists of headless runs, profiling, before/after tables or "Not tested:" lines.
- Write nothing about in-game or human testing, and no placeholder for it.
- Report only checks that were run in this session or recorded on the branch. Never write up a
  check that wasn't run.
- If neither line applies, leave the heading with nothing under it.

### Changelog

Write one entry per thing players will notice, each one short sentence. Usually that's one entry.
The tags are rscadd, rscdel, bugfix, tweak, imageadd, imagedel, experiment and spellcheck. Leave out
caps, numbers, config options and sub-features.

If players won't notice the change, leave out the `:cl:` block and put one line under the
Changelog heading instead: "No CL; non-player-facing change."

## Steps

1. **Collect.**
   - For a branch, run `git log --oneline Bleeding-Edge..HEAD` and
     `git diff Bleeding-Edge...HEAD --stat`, then read the diff.
   - For a PR, run
     `gh pr view <N> --repo vgstation-coders/vgstation13 --json title,body,files,commits`.
   - Look in the diff for added unit tests (new `/datum/unit_test/...` types).
   - Look in the commits and the conversation for linked issues and for auxtools checks that
     were run.
2. **Draft** the title and body into a file in the scratchpad.
3. **Cut.** Read the draft against the rules above and delete anything they rule out. Then check
   that the body is under about 1,200 characters, has no headings besides the four and has no
   table. A big feature may run longer, but only in What this does.
4. **When rewriting an existing PR,** keep any testing lines the user wrote (human or in-game
   testing) word for word, after the unit test and auxtools lines. If you can't tell who wrote a
   line, ask.
5. **Show** the title and body to the user. Post only when they say to, or when their request
   already asked you to open or update the PR.
   - New PR:
     `gh pr create --repo vgstation-coders/vgstation13 --base Bleeding-Edge --head "$(gh api user --jq .login):<branch>" --title "<title>" --body-file <file>`
   - Existing PR:
     `gh api -X PATCH repos/vgstation-coders/vgstation13/pulls/<N> -F body=@<file> -f title="<title>" --jq .html_url`.
     Don't use `gh pr edit`, which fails on this repo.

## Example

PR #39889 was posted at 3,351 characters, with a five-point mechanism list, a benchmark table and a
nine-line testing log. Here it is in this style:

```
Pause mobs in idle space vaults

## What this does
Mobs in space vaults now pause the way planet mobs do. While no living player is within 20 tiles of a vault, the non-player mobs inside it skip `Life()`. Fixed vaults, and vaults on vLevels that already pause, are unaffected.

## Why it's good
Mob-heavy vault rolls kept SSmob running behind all round for mobs nobody was near. On a normal Box roll, SSmob per run went from 192 ms to 156 ms.

## How it was tested
- Added the `vault_mob_pausing` unit test: idle vaults, paused mobs inside the footprint, running mobs outside it.
- Auxtools on Box: verified the paused count matched the NPCs inside vault footprints, that vaults woke when a living player came within 20 tiles and paused again after they left, and that ghosts didn't wake them.

## Changelog
:cl:
 * tweak: Mobs in space vaults no longer process while nobody is nearby.
```
