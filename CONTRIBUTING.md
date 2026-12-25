CONTRIBUTING TO VGSTATION
=========================

# General rules

* **Pull requests must be atomic.**  Change one set of related things at a time.  Bundling sucks for everyone.
 * This means, primarily, that you shouldn't fix bugs **and** add content in the same PR. When we mean 'bundling', we mean making one PR for multiple, unrelated changes.
* **Test your changes.**  PRs that do not compile will not be accepted.
 * Testing your changes locally is incredibly important. If you break the serb we will be very upset with you.
* **Large changes require discussion.**  If you're doing a large, game-changing modification, or a new layout for something, discussion with the community is required as of 26/6/2014.  Map and sprite changes require pictures of before and after.  **MAINTAINERS ARE NOT IMMUNE TO THIS.  GET YOUR ASS IN THE CODE DISCORD.** (link in README.md)
* Merging your own PRs is considered bad practice, as it generally means you bypass peer review, which is a core part of how we develop. The exception is a PR at [review level 1](#review-levels).
* AI-assisted PRs are allowed, so long as they follow all the aforementioned rules.
* Contributors are responsible for their own PRs. Even AI-assisted code is expected to be tested, and their author should be able to explain the choices made. As peer review is (still) an important part of the coding process, *code comments should be readable by a human contributor*. Have a read through your agent's comments and check if you can understand them.

# Balance changes
 * **Balance changes must require that feedback be sought out from the players.** For example, server polls. This does not mean you pop into #code-talk in Discord and ask about it once. Good examples include:
   * Server polls. Duration of the poll should be longer than 24 hours at minimum. Use best judgment.
   * Bringing attention to your PR via in-game OOC, ideally over several time slots.
 * **Balance change PRs need changelogs. Always.**
 * **If you are a collaborator,** allow sufficient time for feedback to be gathered, and make sure that it *has* been gathered.

It is also suggested that you hop into irc.rizon.net #vgstation to discuss your changes, or if you need help.

# Review levels

The "Review level" check on your PR shows what review it needs before it's merged, and whether it has had it. It only informs for now, so sticking to this is up to you.

1. **Contained:** nothing players would notice. An AI review is enough, and you can merge it yourself if you have write access.
2. **Player-facing:** the changelog has anything besides `bugfix` and `spellcheck` entries. Someone else with write access reviews whether it's good for the game. That doesn't have to be an approval and doesn't block merging, but don't merge it yourself.
3. **High-risk:** it changes a file listed in [review_level.py](tools/ci/review_level.py), such as saves, bans or CI scripts, or code in any file that handles what players' clients send (`Topic()` and `ui_act()`) or checks admin rights. Someone else with write access has to read it themselves, not just have an AI review it, and approve it before it's merged. If you change those files again afterwards, they need another look. Don't merge it yourself.

If a PR deserves more review than its level says, add the `Review level 2` or `Review level 3` label, or ask someone who can. Labels only raise the level.

# Other considerations

* If you're working with PNG and/or DMI files, you might want to check out and install the `pre-commit` git hook found [here](tools/git-hooks). This will automatically run `optipng` (if you have it) on your added/modified files, shaving off some bytes here and there.
