---
paths:
  - "icons/**"
  - "**/*.dmi"
---

# Working on icons

- `.dmi` files are PNGs with icon-state metadata in a text chunk. Edit them with a DMI
  editor, not as raw images, or the metadata is lost.
- CONTRIBUTING.md requires before and after pictures for sprite changes.
- CI runs `tools/dmi-validhunt/dmi-validhunt.py icons/` to find broken DMIs.
- When you rename or remove an icon state, search the code and maps for the old
  `icon_state` string. A missing state shows as invisible in game and doesn't fail compilation.
