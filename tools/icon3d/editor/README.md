# Flatpack

Makes and edits the `.3d.dmi` files that OpenDream's tilted camera draws objects with. It's a web page that runs from this folder, with nothing to install and nothing sent anywhere. The format itself is described in `icons/3d_textures.md`.

## Opening it

Open `index.html` in a browser from 2024 or later. Chrome and Edge save straight to the file; Firefox and Safari download it instead.

## Making a model

1. Press **Open** and pick the object's icon, such as `icons/obj/vending.dmi`. If there's a `vending.3d.dmi` beside it, pick both.
2. Press **New model** and pick an icon state. Drag the edge between the front and the top to where it is in the sprite, and set the depth. To make a machine's other states too, such as off and broken, tick them or press **Also add**: they all get the same front and depth.
3. Add boxes for parts that stick out. Move and resize them with the arrows in the 3D view, or type the numbers.
4. Paint the sides on the right, or straight onto the model with the brush above the 3D view. Sides you leave out are filled in by the game, and the view shows how.
5. Look at the model from all four headings with the arrows beside **Game view**.
6. Read the **Problems** tab, then press **Save**. For a new file, pick the folder the 2D icon is in.

Good to know:

- A `.3d.dmi` holds all the models of its icon, so don't replace one that's already there. If you only opened the 2D icon, open the `.3d.dmi` too before you save, and your new models are added to it. Chrome and Edge also check when you save, and offer the same. If a model is in both, yours is used.
- A box is as large as the painted part of its sides. Resizing it changes the art, and erasing a side's edge leaves a nearly invisible pixel there so that the box keeps its size.
- Screens, lights and other overlays have no shape of their own. Pick the model they go on under **Model**, **Drawn on**.
- For a door, tick **Door** under **Model** on every state it has: closed, open, and the ones it flicks as it moves.
- **Shortcuts** lists the keys.

## For maintainers

There's no build step and there are no libraries. `index.html` loads plain scripts in order, and each adds its part to `I3D`. They aren't modules because browsers don't load those from `file://`.

| File | What it does |
| --- | --- |
| `js/png.js`, `js/dmi.js` | Read and write PNG and DMI files. A canvas isn't used for this, as it loses the color of nearly invisible pixels. |
| `js/model.js` | The format: names, how boxes are measured, and every change to a model. |
| `js/render.js` | Draws models as the client does. |
| `js/paint.js`, `js/sprite.js`, `js/checks.js` | Painting, making a model from a sprite, and the Problems tab. |
| `js/merge.js` | Adds new models to a file that already has some. |
| `js/ui/editor.js` | What's open and selected, and undo. |
| `js/ui/` (the rest) | One file for each part of the page. |

- Documents are never changed in place. Every function in `model.js` returns a new one, so undo is a list of earlier documents.
- `model.js` and `render.js` follow `Icon3DResource.cs` and the 3D view in OpenDream's client. Change them when those change.
- Don't save with `showSaveFilePicker()`. Browsers empty the file that's picked there before the page can read it, so `files.js` asks for the folder instead.
- Everything outside `js/ui/` runs without a page. Run the tests with `node --test` in this folder (Node 22 or later). They also read and rewrite every `.3d.dmi` in the repo.
