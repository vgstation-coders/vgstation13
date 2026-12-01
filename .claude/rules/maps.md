---
paths:
  - "maps/**"
---

# Working on maps

- `.dmm` files are in TGM format. Keep the `//MAP CONVERTED BY dmm2tgm.py` header line.
  Prefer StrongDMM, or its MCP tools if they're loaded, over hand-editing large regions.
- Each station has a `maps/<name>.dm` datum next to its `.dmm`. To compile a different map
  locally, set `MAP_OVERRIDE` in `__DEFINES/__compile_options.dm` (numbers are in
  `maps/_map_override.dm`) and don't commit that change. Never tick a map in `vgstation13.dme`.
- Don't put `step_x`, `step_y`, `layer` or `pixel_w` edits on map instances. Run
  `python tools/travis/check_map_files.py maps/` after editing.
- CONTRIBUTING.md requires before and after pictures for map changes. Render the area you
  changed (StrongDMM's `render_map`, or a screenshot) and put it in the PR body.
- To test a map change headlessly, run
  `python tools/headless_test.py --map <name> --control auto`.
