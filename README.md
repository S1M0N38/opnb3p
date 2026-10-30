# opnb3p

A macOS app for configuring the **OnePlus Nord Buds 3 Pro** — noise control, EQ, bass, gestures,
battery. The settings otherwise only exist inside the HeyMelody phone app, which macOS cannot run.

Status: UI skeleton. No Bluetooth code yet — the three panes edit local state seeded from
measured sample snapshots.

> The checkout directory is `~/Developer/projects/opnb3p`; project, target, product and bundle
> are all `opnb3p`.

Prior reverse-engineering of this model — wire format, firmware container, a working CLI — lives
in the sibling repo `../../buds`.

## Requirements

- macOS 26.0 or later
- Xcode 27.1 or later

## Build and run

```bash
make          # list targets
make run      # build + launch
make test     # test suite (nothing to run until a test target exists)
make icon     # validate the icon, then render every appearance
```

The targets wrap `xcodebuild` with this project's scheme and destination — read `Makefile`.
Or open `opnb3p.xcodeproj` in Xcode and press ⌘R.

## Project layout

```
opnb3p.xcodeproj/     Xcode project (synchronized folder group)
Makefile              the build/run/test loop
styleguide/           agreed SF Symbols, rules, mock renders
opnb3p/               app sources, AppIcon.icon, asset catalog, entitlements
.pi/mcp.json          project-scoped MCP: Apple Xcode tools via xcrun mcpbridge
.agents/skills/       xcode-mcp (the only project-local skill)
AGENTS.md             conventions for coding agents
```

## Working with an agent

This repo is set up for [pi](https://github.com/earendil-works/pi-coding-agent):

- **Apple's Xcode MCP only.** `.pi/mcp.json` registers `xcrun mcpbridge`, Apple's built-in server
  (Xcode 26.3+): its own build, test, run, preview and documentation tools. No third-party build MCP.
  - *Attached* (default): the project open in Xcode with Settings → Intelligence → **Allow external
    agents to use Xcode tools**, then approve the alert.
  - *Headless*: `sudo xcrun mcp-server enable` once, then `xcrun mcp-server open opnb3p.xcodeproj`.
  - After cloning, run `pi` in this directory and accept project trust so `.pi/mcp.json` and the
    project skill load.
- **Skills.** `xcode-mcp` travels with the repo. `grilling` (stress-test a plan into numbered
  decisions) and `writing-for-agents` (how to write a doc an agent consumes) are generic and live
  in `~/.agents/skills/`. Apple's own Xcode skills export with
  `xcrun agent skills export --output-dir .xcode-skills` (gitignored).

## Signing and permissions

Ad-hoc signed for local use (`CODE_SIGN_IDENTITY = "-"`), sandboxed, no development team. Set a
team and a stable identifier before distributing.

The bundle declares `com.apple.security.device.bluetooth` and `NSBluetoothAlwaysUsageDescription`
now, before any code scans. Ad-hoc signatures are pinned to the binary's cdhash, so a rebuild
counts as a new app and macOS asks for Bluetooth again; a self-signed code-signing certificate
fixes that once real device work starts.

## Sources

- Apple MCP setup: *Giving external agents access to Xcode* — developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode
- macOS design guidance: *Designing for macOS* — developer.apple.com/design/human-interface-guidelines/designing-for-macos
- `grilling` and `writing-for-agents` vendored from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT)
