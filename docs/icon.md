# App icon

`NordBuds/AppIcon.icon` is the source of truth: `icon.json` plus flat SVG layers in `Assets/`, which
the system composites with Liquid Glass at render time. `make icon` runs `actool` (the validator),
then renders the package in every appearance with Icon Composer's `ictool` into
`.build/icon/render/`. A normal build compiles the same bundle, so no project entry is needed.
Editing the icon means editing the SVG, not the compiled `Assets.car`.

Rules that bite:

- **Four groups, maximum.** `actool` rejects a fifth visible group; `ictool` renders it happily, so
  only `make icon` tells you the truth. The two seam bands and the LED share one non-specular
  `Details` group for this reason.
- **First group in `icon.json` is the front-most**, and inside a group the first layer is. Verified
  against `ictool`; it is the opposite of the order Icon Composer's docs read in.
- **Layer gradients live on the layer** (`"fill": {"linear-gradient": [...]}`), not in the SVG —
  that is the point of Icon Composer. A gradient ending at `0.0` alpha still leaves a hairline; end
  at `0.01`.
- **The seam bands are quadratic paths**, not rectangles: they follow the lid's domed bottom edge.
  Straight bands drift off the curve at the sides and read as a stripe laid over the case.
- **No specular layer inside the lid group.** A gloss or highlight layer in the same group picks up
  a bright rim from the glass engine on its own edge; it needs its own non-specular group, which
  costs one of the four.
- Layers are transparent (the background is the document `fill`), no SF Symbols, no Apple product
  shapes, and default, dark, clear and tinted get reviewed before the icon counts as done.
  Monochrome brightness is derived from the layer colors, so a colored icon goes grey there. The
  mono fills are still unset: hand-editing `fill-specializations` on a layer is **silently
  ignored** — `actool` accepts the shape and `ictool` renders identical pixels, measured under
  `light`, `dark` and `monochrome`, as an object and as a bare string. Only the Icon Composer UI
  writes whatever form works, so this needs a human with the app open. Clear light stays the
  weakest rendition until then.
- **The field is measured, not invented.** Default is Apple's own icon paper, `#FFFFFF → #ECECEC`
  (sampled from Safari's `AppIconUpdated.icns` on this machine, identical in Reminders, Photos and
  Preview); dark is neutral `#0C0C0E → #1D1D21`. Both live in `fill-specializations`. The pale body
  is only 1.8:1 against the paper, so at 16–32 px its bottom edge is carried by the lid's shadow
  alone; deepening the body for the light appearance is the known fix if that ever reads too faint.
