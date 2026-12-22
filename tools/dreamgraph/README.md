# DreamGraph

[DreamGraph](https://github.com/west3436/DreamGraph) looks things up in our DM code: what calls a proc, what a proc
calls, what reads or sets a variable, and what a change could affect. Unlike a text search, it tells apart procs and
variables of the same name on unrelated types, follows overrides and `..()`, and sees inside macros.

It's optional, and nothing here depends on it. It only reads the source, so the game doesn't have to be compiled or
running.

## Install

Needs [Rust](https://rustup.rs) 1.95 or later:

```sh
cargo install --git https://github.com/west3436/DreamGraph --locked
```

Run the same command again to update it.

## Command line

In the repository's folder:

```sh
dreamgraph search forceMove                                    # find types, procs and variables
dreamgraph show /mob/living/death --source                     # a proc, its overrides and its code
dreamgraph callers /mob/proc/ghostize                          # what calls it
dreamgraph uses /obj/structure/closet/welded --changes         # what sets a variable
dreamgraph callees /mob/living/death                           # what it calls
dreamgraph impact /mob/living/adjustBruteLoss --depth 2        # what a change could affect
```

In Git Bash, leave off the first slash (`mob/living/death`), or it turns into a Windows path.

The first lookup takes a few seconds, or up to half a minute on a cold disk. Later ones are quick, and pick up your
edits by themselves. The graph is kept in `.dreamgraph`, which git ignores.

## Coding agents

`dreamgraph mcp` serves the same lookups as an [MCP](https://modelcontextprotocol.io) server. The repository doesn't
register it with any client: add it to yours if you want it. In Claude Code, for you and this repository only:

```sh
claude mcp add dreamgraph -- dreamgraph mcp
```

## What it can't see

- Code that only OpenDream compiles. To see that instead of the BYOND-only code, run `dreamgraph index -D OPENDREAM`
  once, and `dreamgraph index` to go back.
- What an event registered with `register_event` runs, TGUI, and variables set in maps.
- Procs and variables whose name is only known while the game runs.

So if it finds no use of something, search for the name as text too before you remove it.
