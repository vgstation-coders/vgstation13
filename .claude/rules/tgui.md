---
paths:
  - "tgui/**"
  - "code/modules/tgui/**"
---

# Working on tgui

- Interfaces live in `tgui/packages/tgui/interfaces/`. Their DM side is the object's
  `ui_interact`, `ui_data` and `ui_act` procs, with shared code in `code/modules/tgui/`.
- The compiled bundles in `tgui/public/` (`tgui.bundle.js`, `tgui.bundle.css` and friends)
  **are committed**. After changing anything under `tgui/packages/`, rebuild with
  `tools/build/build tgui` (`tools\build\build.bat tgui` on Windows) and commit the updated
  bundles in the same PR.
- `bin/tgui-build` runs the build, lint and tests together. Run it before opening a PR that
  touches tgui.
- Treat every `ui_act` parameter as untrusted input from the client. Validate it, and
  re-check that the user can still use the object.
