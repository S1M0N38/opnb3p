---
name: xcode-mcp
description: Drive Apple's built-in Xcode MCP server from pi to build, test, and preview a macOS app. Use when building or running opn3p, when editing the Xcode project, or when `xcrun mcpbridge` tools are available.
---

# Apple Xcode MCP in this project

`opn3p` uses **only** Apple's official MCP server — no third-party build tools.
It ships with Xcode and is reached through the `xcode` server declared in `.pi/mcp.json`:

```json
{ "command": "xcrun", "args": ["mcpbridge"] }
```

## Preconditions

**Attached mode** (default). Xcode must be running with this project open:

1. `open -a Xcode opn3p.xcodeproj`
2. Xcode → Settings → Intelligence → *Allow external agents to use Xcode tools* is on.
3. Xcode shows an alert when an agent connects — approve it.

**Headless mode** (Xcode 27+, no window). One-time opt-in, then open a workspace:

```bash
sudo xcrun mcp-server enable            # once per machine
xcrun mcp-server open opn3p.xcodeproj   # serve this project
xcrun mcp-server status                 # Permission / running state
xcrun mcp-server show-logs              # agent activity log
```

## Using the tools from pi

The server is configured with `"exposure": "deferred"`, so its tools are not declared
up front. Reach them either way:

- `tool_search` with a query like `build xcode project`, then call the returned tool.
- A `codemode` script:

```js
const tools = await searchTools({ query: "build", namespace: "mcp__xcode" })
// pick the build tool from `tools`, then:
const r = await tools[0].call({ /* arguments from describeTool() */ })
```

Always call `describeTool()` (or `tool_search`) first — the tool set depends on the Xcode
version, and names are not stable across releases.

## Working loop

1. Discover the tools once per session; note the build, test, preview, and docs-search ones.
2. Edit Swift files with the normal file tools — the MCP server is for Xcode capabilities,
   not for reading source.
3. Build through Xcode, or fall back to the CLI when the bridge is unavailable:

```bash
xcodebuild -project opn3p.xcodeproj -scheme opn3p -configuration Debug \
  -derivedDataPath .build build
```

4. Iterate on diagnostics from the build/test result rather than re-running blindly.
5. Run the app with `open .build/Build/Products/Debug/opn3p.app`.

## Gotchas

- If the bridge reports no connection, Xcode is closed, the project isn't open, or the
  Intelligence toggle is off. The headless server needs `mcp-server open` first.
- Do not run `xcodebuild` and an Xcode build of the same scheme at the same time; they
  contend over the same build directory. Build one way per iteration.
- Ad-hoc signing prints `Disabling hardened runtime with ad-hoc codesigning` — expected,
  not a failure.
- MCP results over 20 KB are truncated in the model's view; read the full text from the
  saved file when a build log is long.
