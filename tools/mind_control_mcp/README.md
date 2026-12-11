# Mind Control tools

Tools that let agents, and people, edit the data-driven mind UIs of `code/_onclick/mindUI/schemas/` (their format is
in that folder's README): read, check, edit and write schemas, look at them, and try them in a local server that is
running. The same tools run two ways: from the command line, and as an [MCP](https://modelcontextprotocol.io) server.

It needs Node 22 or later, and no packages. `render_schema` also needs Chrome, Edge or Chromium.

## Command line

Any agent that runs commands can use it, with nothing to set up:

```sh
node tools/mind_control_mcp/server.mjs help                      # the tools
node tools/mind_control_mcp/server.mjs render_schema --help      # a tool's options
node tools/mind_control_mcp/server.mjs get_schema example_panel
node tools/mind_control_mcp/server.mjs render_schema example_panel --zoom 3 --out panel.png
node tools/mind_control_mcp/server.mjs edit_schema example_panel --edits '[{"path": "elements[0].x", "value": 4}]'
```

Options are `--name value` or `--name=value`, named as in the table below; a tool's `id` can also come first. JSON
values (`schema`, `edits`, `preview_data`, `view`) can be given inline, as `@file`, or as `-` to read stdin, and
`--json` gives all the options as one object. Images are written to `--out <file>`, or to a temporary file, and their
path is printed. The exit code is 1 when the tool fails, and 2 when the command line is wrong.

## MCP server

`node tools/mind_control_mcp/server.mjs`, without a tool, serves the same tools over stdio. The repository doesn't
register it with any client: add it to yours if you want it. In Claude Code, for you and this repository only:

```sh
claude mcp add mind-control -- node tools/mind_control_mcp/server.mjs
```

Other MCP clients: run `node tools/mind_control_mcp/server.mjs` over stdio, from the repository or with
`--repo <path>`.

Every mode takes `--repo <path>` (default: the repository it's in), `--live <file>` (default:
`data/mind_control_live.json`) and `--browser <exe>` (or `MIND_CONTROL_BROWSER`; default: the first Chrome, Edge or
Chromium found).

## Tools

| tool | does |
| --- | --- |
| `list_schemas` | every schema, with its counts and problems, and its state in the running server |
| `get_schema` | a schema's file, and its problems |
| `validate_schema` | checks a schema file or object like the server, plus icon files, icon states and DM types |
| `create_schema` | a new schema file, empty or copied from another |
| `write_schema` | writes a whole schema; refused when it has errors, unless `force` |
| `edit_schema` | edits by path, like `{"path": "children[0].elements[2].icon", "value": "icons/ui/16x16.dmi"}`; ops `set` (null removes a key), `insert`, `remove`; `elements[]` appends. All the edits are written, or none |
| `delete_schema` | deletes a schema file |
| `render_schema` | a PNG drawn by Mind Control's page with the real icons, and where every element landed; crop `ui`, `screen` or `editor`, other `preview_data` to try templates and repeats |
| `list_icons`, `icon_states` | the icon files under `icons/`, the states of one |
| `list_dm_types` | the DM types under a base type, read from the code the `.dme` includes |
| `live_status`, `live_reload`, `live_preview`, `live_close`, `live_actions` | the running local server, see below |

Files are written in the format the server and Mind Control save, so the unit test `mind_ui_schema_files` passes.

## Live

When a server started from this repository is running (Dream Daemon with a port, or *Host* in the BYOND pager), and
was compiled with `DEVELOPER_MODE` set to 1 in `__DEFINES/__compile_options.dm` (which turns on `MIND_CONTROL_ENABLED`), it
writes `data/mind_control_live.json`, and every tool that writes a schema reloads it there: the UIs built from it are
rebuilt at once, on everyone's screen. `live_preview` opens a schema on the screen of a connected client with
`+DEBUG`, and `live_actions` returns what its buttons sent. The ops are described in the schemas README.

A schema changed in game with Mind Control and not saved isn't reloaded over (the tools say so); `live_reload` with
`force` does it anyway.

## Watching files without an agent

```sh
node tools/mind_control_mcp/server.mjs --watch
```

reloads every schema file you save into the running server: edit with standalone Mind Control or a text editor, and
see it in game.
