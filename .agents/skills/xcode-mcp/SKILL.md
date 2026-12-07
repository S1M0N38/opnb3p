---
name: xcode-mcp
description: Build, run, test, preview and reconfigure NordBuds through Apple's Xcode MCP server. Use when building or running the app, when a build fails and the log is needed, when editing targets, build settings or entitlements, when rendering a SwiftUI preview, or when checking Apple documentation.
---

# Xcode MCP

`.pi/mcp.json` declares one server: `xcode` → `xcrun mcpbridge`, Apple's own 54 tools, exposure
`deferred`. Nothing else builds this project.

## One script per round trip

Write the whole iteration — discover, act, branch on the result — as a single `codemode` script.
Separate calls per step lose the log and the follow-up between turns.

```js
const [t] = await searchTools("build project", { namespace: "mcp__xcode" })
// t.description holds the TypeScript declaration: exact name and argument shape

const ws = await tools.mcp__xcode__XcodeOpenWorkspace({
  path: "/Users/you/Developer/projects/opnb3p/NordBuds.xcodeproj",
})
const build = await tools.mcp__xcode__BuildProject({
  workspaceIdentifier: ws.structuredContent.workspaceIdentifier,
})

const { buildResult, errors, fullLogPath } = build.structuredContent
console.log(buildResult)
for (const e of errors) console.log(e.classification, e.message, e.filePath, e.lineNumber)
if (errors.length === 0 && !buildResult.includes("success")) console.log(fullLogPath)
```

Tool names are `tools.mcp__xcode__<Name>`. `searchTools("<task>", { namespace: "mcp__xcode" })`
returns the declaration — read it rather than guessing an argument.

- **The approval is a tool call.** Every other tool answers *"This agent isn't approved to use
  Xcode's tools yet"* until `XcodeOpenWorkspace` succeeds. It returns the `workspaceIdentifier`
  that headless calls take.
- **Paths inside Xcode are project-relative.** `RenderPreview` on `NordBuds/ContentView.swift`; a
  filesystem path answers `FileNotFoundError`.
- **Edit sources with the file tools.** The server is for what Xcode knows: build, test, run,
  preview, targets, build settings, entitlements, Apple docs.

## Modes

**Attached** (default): Xcode open on the project, Settings → Intelligence → *Allow external
agents to use Xcode tools*, then approve the alert. Diagnoses land in the Xcode issue navigator.

**Headless** (no Xcode window): one-time `sudo xcrun mcp-server enable`, then `xcrun mcp-server
open NordBuds.xcodeproj`; `status` shows open workspaces, `show-logs` the agent activity. Builds,
tests, debugger commands and preview snapshots all work here — the snapshot PNG path comes back
in `structuredContent.previewSnapshotPath`.

## Fallback

`make build` / `make run` — the Makefile carries the scheme, destination and `.build/` derived
data. Pick one builder per iteration: MCP builds into `~/Library/Developer/Xcode/DerivedData`,
make builds into `.build/`.

## The live app

`RenderPreview` shows states; it cannot press anything. A menu, a sheet, a row selection or a
resize only tells the truth in a running window — `tools/axctl.swift` drives that window through
the Accessibility API without stealing focus or moving the cursor.

```
make check                                  # build + relaunch + tree + window shot
make ui | make shot | make ax
.build/axctl find|select|press|click|set|focus|read|wait|shot …
```

Selectors are `id:` (add `label:`, `role:`, `text:`, or `label~:` for contains; comma-joins AND):

```
.build/axctl find "id:sound.eq-preset"
.build/axctl select "id:sidebar.sound"     # row selection, no key window needed
.build/axctl press "id:sound.game-mode"
.build/axctl set "id:sound.basswave.level" AXValue 7
.build/axctl wait "id:sound.eq-preset" --value Custom --timeout 3
.build/axctl shot .build/shots/sound.png
```

- Every pressable control must carry an `AXID` identifier before it can be driven; add it to
  `NordBuds/Accessibility/AXID.swift` and to the view, never invent a selector string inline.
- Popup menus: `click` the pop-up, then `click 'role:AXMenuItem,label:Custom'`. The menu items do
  appear in the tree while the menu is open — but only then, so read the value back with `find`
  rather than assuming.
- Custom drag controls (the EQ faders) expose no slider role: they are `AXUnknown` with
  `AXIncrement`/`AXDecrement`, and their value is in `AXValueDescription`. Drive them with
  `.build/axctl adjust "label:1 kHz band" up --times 3`; `read` understands that attribute.
- The Sidebar's identifier lands on the row's `AXStaticText`, not the `AXRow` — that is why
  `select` walks up to the row and sets the outline's selection instead of clicking.
- `screencapture` and the AX API need Screen Recording and Accessibility permission for the
  process running the agent. If `find` prints nothing at all, that is the first thing to check.
- The two loops compose: `make check` for behaviour, then `make sheet ARGS="…"`
  (`tools/sheet.swift`) to stack preview renders and live shots into one review image.

## Gotchas

- Ad-hoc signing prints `Disabling hardened runtime with ad-hoc codesigning` on every build.
  Expected, not a failure.
- A missing tool usually means an older Xcode, not a broken config; the tool set tracks the
  Xcode version.
- Results over 20 KB are truncated in context — read `fullLogPath` from disk for long logs.
