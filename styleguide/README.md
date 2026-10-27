# styleguide

The visual decisions that outlive one screen: which SF Symbols this app uses, why, and the rules
that keep new ones consistent. Agreed 2026-10-27 from a rendered candidate sheet, verified against
this Mac's SF Symbols catalog.

- `symbols.json` — the set: role, symbol name, sample label and value.
- `render.swift` — draws that JSON to `mock-light.png` / `mock-dark.png`; an unknown name renders
  red, which is the signal that the file is stale.
- `make mock` — re-render after editing the JSON.

## Rules

- **Outline with text, fill for selection.** A symbol beside a label is the list and toolbar form;
  the filled variant belongs to a selected or accent-tinted state.
- **Match the text weight.** 13 pt regular text takes a regular symbol, not a bold one.
- **Let the system tint it.** Monochrome or hierarchical, colored by the accent and vibrancy
  context; a hard-coded color breaks Increase Contrast and vibrancy.
- **Icon plus word for anything unfamiliar.** Multipoint, LHDC, wear detection fail the
  "recognizable without a legend" test, so they never appear as a bare glyph.
- **No SF Symbols in the app icon.** Apple forbids symbols — and images confusingly similar — in
  app icons and logos. The icon is original artwork in `opnb3p/AppIcon.icon` (edit the SVG layers,
  then `make icon`), built in Icon Composer's format, never an SF Symbol.
- **Accessibility.** `.accessibilityLabel` on icon-only controls, `.accessibilityHidden(true)` on
  decorative glyphs.

## What is not in the set

| Tempting | Why not |
|---|---|
| `airpods*`, `beats.*`, `siri`, `person.spatialaudio.*` | Restricted set (663 names): displayable, not customizable, and they depict Apple products — the wrong brand for OnePlus buds |
| `headphones`, `headphones.over.ear` | Over-ear; wrong product type |
| `earbuds.stemless` | Round buds; the Nord Buds 3 Pro have stems |
| `sparkles`, `1.circle`…`3.circle` | Vague for "assistant"; numerals do not say "tap" |
| Any emoji | No optical weight, no tinting, no appearance adaptation |

`ear` and `ear.badge.waveform` are in the set but flagged in the JSON: noise control needs three
distinct silhouettes and SF Symbols has none for ANC. Default to a text-only picker — Apple's own
AirPods pane does — and treat a custom symbol trio as the upgrade, not the starting point.

## Mockups

The mock is code, not a picture: one named `#Preview` per design question, rendered inside Xcode.
That is the workflow Apple's own design team describes in *Create UI prototypes using agents in
Xcode* (WWDC26 session 227): ask for several named variants, remix the parts that work, repeat.
Over the Xcode MCP, `RenderPreview` turns any of them into a PNG for review.

`mock-*.png` here is the reference for glyph choice and pairing, not a layout spec — when a
rendered preview and this sheet disagree, the preview wins and the JSON gets updated. Layout is
still undecided, including the per-bud question: two `earbuds.in.ear.*` glyphs or one `earbuds`
glyph with `L 80% · R 75% · Case 40%` on a single line.

## Sources

- SF Symbols and interface-icon guidance — developer.apple.com/design/human-interface-guidelines/sf-symbols, …/icons
- Apple Design Resources (macOS 27 UI kit for Figma and Sketch, Icon Composer) — developer.apple.com/design/resources
- *Create UI prototypes using agents in Xcode* — developer.apple.com/videos/play/wwdc2026/227
- Figma MCP server, for design context instead of screenshots — developers.figma.com/docs/figma-mcp-server
