# opn3p

A macOS app for configuring one specific model of headphones.

Status: hello-world skeleton. No device communication yet.

## Requirements

- macOS 26.0 or later
- Xcode 27.1 or later

## Build and run

```bash
xcodebuild -project opn3p.xcodeproj -scheme opn3p -configuration Debug \
  -derivedDataPath .build build
open .build/Build/Products/Debug/opn3p.app
```

Or open `opn3p.xcodeproj` in Xcode and press ⌘R.

## Project layout

```
opn3p.xcodeproj/     Xcode project (synchronized folder group)
opn3p/               app sources, asset catalog, sandbox entitlements
.pi/mcp.json         project-scoped MCP: Apple Xcode tools via xcrun mcpbridge
.agents/skills/      grilling, xcode-mcp
AGENTS.md            conventions for coding agents
```

## Working with an agent

This repo is set up for [pi](https://github.com/earendil-works/pi-coding-agent):

- **Apple's Xcode MCP only.** `.pi/mcp.json` registers `xcrun mcpbridge`, Apple's built-in
  server (Xcode 26.3+). It exposes Xcode's own build, test, preview and documentation tools.
  No third-party build MCP is configured.
  - Requires the project open in Xcode with *Settings → Intelligence → Allow external agents
    to use Xcode tools* enabled, or headless mode: `xcrun mcp-server enable` then
    `xcrun mcp-server open opn3p.xcodeproj`.
  - After cloning, run `pi` in this directory and accept project trust so `.pi/mcp.json`
    and the project skills load.
- **Skills.** `grilling` (stress-test a plan into a numbered round of decisions) and
  `xcode-mcp` (how to drive Apple's server). Apple's own Xcode skills are exportable:
  `xcrun agent skills export --output-dir .xcode-skills` — the directory is gitignored.

## Sources

- Apple MCP setup: *Giving external agents access to Xcode* — developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode
- macOS design guidance: *Designing for macOS* — developer.apple.com/design/human-interface-guidelines/designing-for-macos
- `grilling` skill vendored from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT)

## Signing

Ad-hoc signed for local use (`CODE_SIGN_IDENTITY = "-"`), sandboxed, no development team.
Set a team and a stable bundle identifier before distributing.
