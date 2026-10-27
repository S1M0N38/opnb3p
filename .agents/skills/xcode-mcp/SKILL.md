---
name: xcode-mcp
description: Build, run, test, preview and reconfigure opnb3p through Apple's Xcode MCP server. Use when building or running the app, when a build fails and the log is needed, when editing targets, build settings or entitlements, when rendering a SwiftUI preview, or when checking Apple documentation.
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
  path: "/Users/you/Developer/opn3p/opnb3p.xcodeproj",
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
- **Paths inside Xcode are project-relative.** `RenderPreview` on `opnb3p/ContentView.swift`; a
  filesystem path answers `FileNotFoundError`.
- **Edit sources with the file tools.** The server is for what Xcode knows: build, test, run,
  preview, targets, build settings, entitlements, Apple docs.

## Modes

**Attached** (default): Xcode open on the project, Settings → Intelligence → *Allow external
agents to use Xcode tools*, then approve the alert. Diagnoses land in the Xcode issue navigator.

**Headless** (no Xcode window): one-time `sudo xcrun mcp-server enable`, then `xcrun mcp-server
open opnb3p.xcodeproj`; `status` shows open workspaces, `show-logs` the agent activity. Builds,
tests, debugger commands and preview snapshots all work here — the snapshot PNG path comes back
in `structuredContent.previewSnapshotPath`.

## Fallback

When the bridge is down, the CLI is the same app with the same settings:

```bash
xcodebuild -project opnb3p.xcodeproj -scheme opnb3p -configuration Debug \
  -derivedDataPath .build build
```

Pick one builder per iteration: MCP builds into `~/Library/Developer/Xcode/DerivedData`, the CLI
into `.build`.

## Gotchas

- Ad-hoc signing prints `Disabling hardened runtime with ad-hoc codesigning` on every build.
  Expected, not a failure.
- A missing tool usually means an older Xcode, not a broken config; the tool set tracks the
  Xcode version.
- Results over 20 KB are truncated in context — read `fullLogPath` from disk for long logs.
