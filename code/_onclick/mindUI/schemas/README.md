# Mind UI schemas

A mind UI can be described by a JSON file in this folder instead of (or as well as) DM types. Schemas are read from
disk when the server starts, and are edited visually with **Mind Control**, in game or on its own (see below).

The runtime is in `code/_onclick/mindUI/_mindUI_schema.dm`, Mind Control's server side in `_mind_control.dm` and its
page in `html/mind_control.html`.

## Mind Control

Mind Control draws the schema on a screen of the size you choose, with its preview data. Elements can be dragged,
nudged with the arrow keys and edited in the inspector, and the JSON can be edited directly. It runs two ways:

- **In game**: the *Mind Control* verb of the **Debug** tab, for admins with `+DEBUG` (the Coder rank has it), in
  builds with `MIND_CONTROL_ENABLED`: set `DEVELOPER_MODE` to 1 in `__DEFINES/__compile_options.dm`. Unit test builds
  have it too; production builds don't. Every change rebuilds, at once, every window built from the schema, including a live preview window on your own
  screen whose buttons show their action in the *Actions* tab instead of doing it. *Save* writes the file on the
  server's disk, so on a local test server it lands in your working copy.
- **Standalone**: open `html/mind_control.html` in Chrome or Edge, no server needed. Click *Open folder* and pick the
  repository folder (the one with `vgstation13.dme`). Mind Control then lists the schemas of this folder, draws their
  icons from the `.dmi` files, checks them like the server does, and *Save* writes the file. The folder is remembered:
  next time, *Reopen* opens it again. What standalone can't do: show the live preview on a game screen, list or check
  DM types (`type`, `item_types` are only checked to look like type paths). Browsers that can't open folders, like
  Firefox, get *Open files* instead, which reads schema files, and *Save* downloads them.

Both save a schema in the same format, so saving a schema that didn't change doesn't change its file. The unit test
`mind_ui_schema_files` fails if a file isn't in that format. Both, and the MCP server below, share the format's code:
`html/mind_control_core.js`.

## Live reload on a local server

A server started from your working copy (Dream Daemon with a port, or *Host* in the BYOND pager) and compiled with
`MIND_CONTROL_ENABLED` (`DEVELOPER_MODE` 1, see above) writes `data/mind_control_live.json` when it starts: its port and a random token. Tools on the same machine use it to call
the server's `world/Topic()` with `mind_control=<op>&token=<token>`; other machines and wrong tokens are refused. Ops:

| op | does |
| --- | --- |
| `status` | the loaded schemas (`users`: UIs built from it, `dirty`: changed in game and not saved), the connected clients with `+DEBUG` |
| `reload` (`id`, `force`) | reads that schema's file again (every schema without `id`), which rebuilds the UIs built from it. Refused for a schema changed in game and not saved, unless `force=1` |
| `preview` (`id`, `ckey`) | opens the schema's preview window on that `+DEBUG` client's screen (default: the only one); its Mind Control page follows |
| `close` (`ckey`) | closes that client's previews |
| `actions` (`since`) | what preview buttons sent (`action`, `params`, `schema`, `ckey`), after that `seq` number |

So you can edit schema files with anything and see them change in game:

- **Agents** use the tools below, whose writing tools reload every schema they write.
- **You**, with standalone Mind Control or a text editor: run `node tools/mind_control_mcp/server.mjs --watch`, and
  every schema file you save is reloaded into the running server.

## Tools for agents

`tools/mind_control_mcp/server.mjs` lets agents work on schemas: read, check, edit and write them in the saved format,
render them with Mind Control's own drawing code and the real icons (in a headless Chrome, Edge or Chromium), and, when
a local server runs, reload them, preview them on your screen and read what their buttons sent. The same tools run from
the command line (`node tools/mind_control_mcp/server.mjs help`), for any agent that runs commands, and as an MCP
server, for MCP clients that you set up to use it. Needs Node 22 or later and nothing else. See its
[README](../../../../tools/mind_control_mcp/README.md).

## Using a schema from code

```dm
// A window made only of a schema, opened on a host
user.OpenSchemaWindow("example_panel", src)

// Any window type can also be opened with a schema, which adds the schema's elements and children to its own
user.OpenWindow(/datum/mind_ui/window/my_window, src, "my_schema")

// Or a code-defined UI (window, HUD or child) builds a schema after its element_types_to_spawn and sub_uis_to_spawn
/datum/mind_ui/my_hud
	uniqueID = "My HUD"
	schema_id = "my_hud"
```

Code-driven UIs keep working unchanged, and the two can be mixed:

- a schema element can be a DM element type (`"type"`), positioned and styled by the schema;
- a schema child can be a DM UI type (`"type"`);
- a DM UI can set `schema_id` to build a schema's elements next to its own.

### Host data

Text, icon states, tooltips, `show_if`, `repeat` and action params can read data from the window's host, which
returns it from `mind_ui_data()`, like TGUI's `ui_data()`:

```dm
/obj/machinery/vending/mind_ui_data(var/mob/user, var/datum/mind_ui/window/ui)
	return list(
		"credits" = credits,
		"products" = list(list("name" = "Cola", "price" = 5), list("name" = "Chips", "price" = 3)),
	)

/obj/machinery/vending/mind_ui_act(var/action, var/list/params, var/mob/user, var/datum/mind_ui/window/ui)
	switch (action)
		if ("vend")
			...
			return TRUE // refreshes every window open on src, which reads mind_ui_data() again
```

Call `update_mind_uis(src)` when the data changes for another reason. UIs that aren't windows get their data from
`/datum/mind_ui/proc/GetSchemaData()`, and can handle their actions by overriding `/datum/mind_ui/proc/SchemaAct()`.

`ui.GetSchemaElement("id")` returns the element built from the schema element with that `id`.

Schemas never name procs: behaviour stays in DM. A button sends its `action` and `params` to the host's
`mind_ui_act()`, and what it shows comes from the host's `mind_ui_data()`. An element that needs its own behaviour is
a DM element type used through `"type"`. In Mind Control's previews the host is Mind Control itself, which shows
`preview_data` and only logs actions; to try a schema with its real procs, open it on its real host, with
`OpenSchemaWindow()`.

## Format

All keys are optional unless stated. Keys the format doesn't know are kept, and reported as warnings.

### Root

| Key | Type | Default | |
|---|---|---|---|
| `version` | number | `1` | Format version. |
| `id` | string | **required** | `[a-z0-9_]+`, same as the file name. |
| `description` | string | | What the UI is for. |
| `anchor_x` | anchor | `"CENTER"` | Horizontal screen anchor, see *Coordinates*. |
| `anchor_y` | anchor | `"CENTER"` | Vertical screen anchor. |
| `layer_group` | `"A"`..`"D"` | `"A"` | Added to every layer so UIs don't overlap: A = 0, B = 3, C = 6, D = 9. |
| `single_instance` | bool | `false` | Windows only. Opening it closes the user's other windows of this schema. |
| `elements` | array | `[]` | Elements, see below. |
| `children` | array | `[]` | Child UIs, see below. |
| `preview_data` | object | `{}` | Host data used by Mind Control's preview. Ignored by real windows. |

### Elements

| Key | Type | Default | |
|---|---|---|---|
| `id` | string | | Name used by `GetSchemaElement()` and Mind Control. |
| `kind` | string | `"image"` | `image`, `button` (hover state, tooltip, action), `close` (closes the window) or `move` (drags the window). |
| `type` | type path | | A DM element type to spawn instead of `kind`. Only `name`, `icon`, `icon_state` (no templates), `x`, `y`, `layer`, `alpha`, `color` and `mouse_opacity` apply to it. |
| `name` | string | | Shown when examined or hovered. |
| `icon` | path | none (`icons/ui/16x16.dmi` for `close` and `move`) | A `.dmi` or `.png` under `icons/`. |
| `icon_state` | template | `""` (`"close"`, `"move"`) | |
| `x`, `y` | number | `0` | Pixel offset of the bottom left corner of the icon from the UI's anchor. |
| `layer` | layer | `"BACK"` for images, `"BUTTON"` otherwise | `"BACK"` (10), `"BUTTON"` (11), `"FRONT"` (12), or a number. |
| `alpha` | 0-255 | `255` | |
| `color` | `#rrggbb` | | Multiplies the icon. |
| `mouse_opacity` | 0, 1, 2 | `1` | 0 lets clicks through. |
| `hover_state` | bool | `true` if the icon has an `<icon_state>-hover` state, `false` on images | Switch to `<icon_state>-hover` while hovered. |
| `tooltip_title` | template | `name` | Title of the tooltip. Without `tooltip`, the tooltip is only this title (not on `image`). |
| `tooltip` | template | | Tooltip shown while hovered (not on `image`). |
| `text` | template | | Text drawn over the element (maptext). |
| `text_x`, `text_y` | number | `0` | Offset of the text box from the element. |
| `text_width`, `text_height` | number | `128`, `32` | Size of the text box. Text starts at its top left. |
| `font` | string | `"Consolas"` | |
| `font_size` | string | `"8pt"` | `pt` or `px`. |
| `text_color` | `#rrggbb` | `"#ffffff"` | |
| `text_align` | string | `"left"` | `left`, `center` or `right`. |
| `text_outline` | `#rrggbb` | | Draws a 1px outline of that color around the text. |
| `show_if` | condition | | The element is hidden unless the condition is true. |
| `action` | string | | Clicking calls `Act(action, params)`, which calls the host's `mind_ui_act()`. |
| `params` | object | `{}` | Params sent with `action` and `item_action`. String values are templates. |
| `click_state` | string | | Icon state flicked when clicked. |
| `item_action` | string | | Clicking while holding an item calls `Act(item_action, params)` instead. The host reads the item from the user's hand. |
| `item_types` | array of type paths | any item | Items `item_action` accepts. |
| `art_scale`, `art_y` | number | `1`, `0` | For element types that draw a picture of something, like vending product slots: how many times bigger to draw it, and how many pixels higher. |
| `hit_x`, `hit_y`, `hit_width`, `hit_height` | number | | For element types that take clicks in a box of their own, like the vending product bin: the box, from the element's `x` and `y`. |

### Children

A child is a group of elements that moves together, and can be repeated or hidden as a whole.

| Key | Type | Default | |
|---|---|---|---|
| `id` | string | | |
| `type` | type path | | A DM `/datum/mind_ui` type to spawn instead. Only `id`, `x` and `y` apply to it. |
| `anchor_x`, `anchor_y` | anchor | the parent's | |
| `x`, `y` | number | `0` | Pixel offset of the whole child from its parent. |
| `layer_group` | `"A"`..`"D"` | the parent's | |
| `display_with_parent` | bool | `true` | Shown and hidden with its parent. |
| `never_move` | bool | `false` | Stays in place when the window is dragged. |
| `show_if` | condition | | The child is hidden unless the condition is true. |
| `repeat` | data path | | One copy of the child per entry of that list. |
| `as` | string | `"item"` | Name of the current entry in templates. |
| `columns` | number | `1` | Copies per row. `0` puts every copy on a single row. |
| `step_x`, `step_y` | number | `32`, `-32` | Offset between columns and between rows. |
| `max` | number | `50` | Most copies made (100 at most). |
| `elements`, `children` | array | `[]` | |

### Templates and conditions

A *template* is a string where `{path}` is replaced by a value from the host's data: `"Credits: {credits}"`.
A path is a list of keys separated by dots (`{user.name}`); a number picks a list entry (`{products.1.name}`, 1-based), and in an object it's an ordinary key.
Inside a repeated child, the first key is looked up in the repeat first: `{item.name}`, `{index}` (1-based position)
and `{key}` (when the list is an object). Nested repeats look in the innermost one first.

Numbers are written as they are, `true` and `false` as `1` and `0`, null, lists and objects as nothing.
Values are HTML-escaped in `text`, `tooltip_title` and `tooltip`.

A *condition* is a data path, true unless its value is null, `0`, `""` or an empty list or object.
`"!path"` negates it.

### Coordinates

Positions are in pixels from the bottom left of the screen, `y` going up. With a view of `W` x `H` tiles of 32 pixels:

| Anchor | Pixel |
|---|---|
| `LEFT`, `WEST` | 0 |
| `RIGHT`, `EAST` | (W - 1) * 32 |
| `CENTER` (x) | (W - 1) / 2 * 32 |
| `BOTTOM`, `SOUTH` | 0 |
| `TOP`, `NORTH` | (H - 1) * 32 |
| `CENTER` (y) | (H - 1) / 2 * 32 |
| `<anchor>+n`, `<anchor>-n` | the anchor, plus or minus n tiles |
| `n` | tile n, counted from 1: (n - 1) * 32 |

An element's icon is drawn with its bottom left corner at
`anchor + (sum of the x, y of the UI and its parent children) + (repeat offset) + (element x, y)`, and extends right
and up. Copies of a repeated child are offset by `column * step_x, row * step_y`, counting from 0.
Elements are drawn by layer (plus the layer group), then in order.

## Mind Control protocol

Mind Control is a single page, `html/mind_control.html`, read from disk each time the verb opens it, so it can be
changed without recompiling. The server replaces `__MUI_REF__` in it with the reference of the player's
`/datum/mind_control`. If the token is still there, the page isn't running in game and works standalone.

Messages are JSON objects with a `type`. The page sends them by navigating to `byond://?src=<ref>&p=<message>`,
one at a time with an increasing `seq`, and waits for `{"type": "ack", "seq": n}` before sending the next one.
A message longer than 1500 characters once URL encoded is cut in chunks sent one by one as
`byond://?src=<ref>&cid=<id>&ci=<1..n>&cn=<n>&p=<chunk>`, each answered by `{"type": "chunk_ack", "cid", "ci"}`.
The server calls `window.muiReceive(json)` on the page.

| Page to server | |
|---|---|
| `ready` | Sent once loaded. Answered by `init`. |
| `select {id}` | Edit that schema. Answered by `schema`. |
| `ops {id, ops: [{p, v}]}` | Sets the value at path `p` (an array of keys and 0-based indexes) to `v`; a null `v` removes the key. An empty `p` replaces the whole schema. Answered by `status`. |
| `create {id, copy_from}` | Creates a schema, empty or copied from another. Answered by `schemas` and `schema`. |
| `save {id}` | Writes the schema to this folder. Answered by `status` and `toast`. |
| `revert {id}` | Reloads the schema from its file. Answered by `schema`. |
| `reload_all` | Reloads every schema from disk. Answered by `schemas` and `schema`. |
| `icon {icon, state}` | Asks for a preview image. Answered by `icon`. |
| `icon_states {icon}` | Answered by `icon_states`. |
| `preview {on}` | Shows or hides the live preview window on its user's own screen. Answered by `status`. |

| Server to page | |
|---|---|
| `init {view: {w, h}, schemas, current, can_save, preview, icons, element_types, ui_types, layers, groups}` | `schemas` is a list of `{id, file, dirty, users}`, `element_types` of `{path, icon, state, x, y, layer}`. |
| `schemas {schemas}` | |
| `schema {id, data, file, dirty, problems, users, follow}` | `problems` is a list of `{level, path, message}`, `level` being `error` or `warning`, and `path` like `elements[2].icon`. The page switches to it when `follow` is set (a live `preview`), and otherwise only if it is the schema it edits or asked for. Also sent when a live `reload` read the schema it edits. |
| `status {id, dirty, problems, users, preview}` | |
| `icon {icon, state, src, w, h, missing}` | `src` is the file name of a PNG of the first frame, facing south, sent with `browse_rsc()`. Null if the icon file can't be read. |
| `icon_states {icon, states}` | |
| `action {action, params}` | A button of the preview window was clicked. |
| `toast {level, message}` | `level` is `info`, `warning` or `error`. |
