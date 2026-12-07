# Mind Control MCP server

An [MCP](https://modelcontextprotocol.io) server that lets agents edit the data-driven mind UIs of
`code/_onclick/mindUI/schemas/` (their format is in that folder's README): read, check, edit and write schemas, look at
them, and try them in a local server that is running.

It needs Node 22 or later, and no packages. `render_schema` also needs Chrome, Edge or Chromium.

## Setup

Claude Code picks it up from the repository's `.mcp.json` (it asks before starting it). Otherwise:

```sh
claude mcp add mind-control -- node tools/mind_control_mcp/server.mjs
```

Other MCP clients: run `node tools/mind_control_mcp/server.mjs` over stdio, from the repository or with
`--repo <path>`.

Options: `--repo <path>` (default: the repository it's in), `--live <file>` (default: `data/mind_control_live.json`),
`--browser <exe>` (or `MIND_CONTROL_BROWSER`; default: the first Chrome, Edge or Chromium found).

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
