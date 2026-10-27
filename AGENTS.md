# AGENTS.md

Guidance for coding agents (pi) working in this repository.

## What this is

`opn3p` — a macOS app (SwiftUI) for configuring one specific model of headphones.
Current state: hello-world skeleton, no hardware code yet.

## Toolchain

| | |
|---|---|
| Xcode | 27.1+ (`xcode-select -p` → `/Applications/Xcode.app/Contents/Developer`) |
| Swift | 6.0 language mode (`SWIFT_VERSION = 6.0`), strict concurrency |
| Deployment target | macOS 26.0 |
| Bundle ID | `com.s1m0n38.opn3p` |
| Signing | ad-hoc (`CODE_SIGN_IDENTITY = "-"`), sandboxed, no team |

## Layout

```
opn3p.xcodeproj/          project (synchronized folder group — new files are picked up automatically)
opn3p/
  opn3pApp.swift          @main App, scenes, commands
  ContentView.swift       root view
  opn3p.entitlements      sandbox entitlements
  Assets.xcassets/         asset catalog (AppIcon placeholder, no artwork yet)
.pi/mcp.json              project-scoped MCP servers (Apple Xcode tools)
.agents/skills/           project skills (grilling, xcode-mcp)
```

`opn3p.xcodeproj` uses `PBXFileSystemSynchronizedRootGroup`: files added under `opn3p/`
are compiled without editing the project file. Do not hand-add `PBXBuildFile` entries.

## Build, run, test

```bash
xcodebuild -project opn3p.xcodeproj -scheme opn3p -configuration Debug \
  -derivedDataPath .build build
open .build/Build/Products/Debug/opn3p.app
```

Prefer Apple's Xcode MCP tools when they are available (they also build, test and render
previews inside the open Xcode window). See `.agents/skills/xcode-mcp/SKILL.md`.

## Code style

- SwiftUI + AppKit only where SwiftUI can't express the platform behavior.
- One type per file, file named after the type. Views are `struct`, small, `#Preview` included.
- No force-unwraps, no `try!`, no `!` implicitly-unwrapped properties.
- `@Observable` for model state; no singletons unless the platform requires one.
- Accessibility is part of done: labels for icon-only controls, Dynamic Type, keyboard access.
- Strings user-visible and localizable; `String(localized:)` when text grows past the skeleton.
- No third-party dependencies without asking first; prefer Apple frameworks.
- Keep the app sandboxed. New capability = new entitlement in `opn3p.entitlements`, documented.

## macOS platform expectations (HIG)

- Menu bar gets every command; window is resizable; no UI that assumes a fixed size.
- Single window: `CommandGroup(replacing: .newItem)` stays empty until multi-window is a real feature.
- Settings live in a `Settings` scene (⌘,), not in the main window, once preferences exist.
- Respect system appearance (light/dark), accent color, and reduced motion.

## Commits

Conventional Commits, imperative mood, ≤72 char subject:

```
feat: add device discovery via CoreBluetooth
fix: keep window size when toggling sidebar
chore(mcp): pin xcode bridge exposure
docs: document signing setup
```

One logical change per commit; body explains *why* when the subject can't. Never commit
`.build/`, `xcuserdata/`, or `.xcode-skills/`.

## Skills

- `grilling` — run it before large or ambiguous changes; it turns open decisions into a
  numbered round of questions with recommendations.
- `xcode-mcp` — how to drive Apple's Xcode MCP server from pi.
- Apple's own Xcode skills (SwiftUI specialist, App Intents, testing) are not vendored:
  `xcrun agent skills export --output-dir .xcode-skills` then read the relevant `SKILL.md`.
