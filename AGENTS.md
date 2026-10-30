# AGENTS.md

Guidance for coding agents (pi) working in this repository.

## What this is

`opnb3p` — a macOS app for configuring the **OnePlus Nord Buds 3 Pro** (product `0x064414`):
noise control, EQ, BassWave, gestures, battery, find-my-buds — the settings the HeyMelody
phone app owns on Android, which macOS has no way to reach.

**One model only.** Every byte, option list and quirk is specific to `0x064414` on firmware
`155.155.100`. There is no product abstraction to keep, and no reason to write one. Features
other OnePlus models have (Zen mode, AI Translate, Spotify Tap, GMN) store on this firmware but
never dispatch, so the UI must not offer them: an option list is a fact about this device, not a
guess.

State: UI skeleton, no Bluetooth code yet. The Round 2 shell is the app: `ContentView` is a
`NavigationSplitView` over three panes, all editing an `@Observable` `BudsModel` seeded from
measured sample snapshots. Every edit is local; no write reaches the buds. The checkout
directory is `~/Developer/projects/opnb3p`; project, target, product and bundle are all `opnb3p`.

**Prior research lives in `../../buds`** (`~/Developer/buds`) — a private repo with a working CLI
and menu-bar app for this exact model. Read `../../buds/docs/protocol.md` before designing
anything that touches the device, and `../../buds/app/README.md` for the hardware caveats already
paid for. It is reference, not a dependency: nothing here imports it.

## Toolchain

| | |
|---|---|
| Xcode | 27.1+ |
| Swift | 6.0 language mode, strict concurrency, `MainActor` default isolation |
| Deployment target | macOS 26.0 |
| Bundle ID | `com.s1m0n38.opnb3p` |
| Signing | ad-hoc (`CODE_SIGN_IDENTITY = "-"`), sandboxed, no team |
| Capabilities | App Sandbox, `com.apple.security.device.bluetooth`, `NSBluetoothAlwaysUsageDescription` (both in place, unused until CoreBluetooth lands) |

## Layout

```
opnb3p.xcodeproj/          project (synchronized folder group — new files compile automatically)
Makefile                   the build/run/test loop
opnb3p/
  AppIcon.icon/            app icon source: icon.json + editable SVG layers
  opnb3pApp.swift          @main App, scenes, commands
  opnb3p.entitlements      sandbox + bluetooth
  Assets.xcassets/         asset catalog (the icon is not here; it is AppIcon.icon)
  Model/BudsSnapshot.swift   one measured device read (values from fw155, not guesses)
  Model/GestureProfile.swift a named set of five gestures for one bud
  Model/BudsModel.swift      @Observable editable state; the seam CoreBluetooth will feed
  Model/SampleBuds.swift     measured sample snapshots for previews and the app today
  Views/ContentView.swift    sidebar + pane switch; the app's single window
  Views/OverviewPane.swift   case, buds, battery rails, per-bud profile, dual connection
  Views/SoundPane.swift      noise control, listening, EQ, BassWave
  Views/ConnectionSection.swift dual connection switch, linked hosts, add flow
  Views/PairDeviceSheet.swift   the case-button pairing steps
  Views/GesturesPane.swift   the profile library
  Views/BatteryDial.swift    ring battery level
  Accessibility/AXID.swift   stable identifier for every control an agent or test drives
.pi/mcp.json               project-scoped MCP: Apple Xcode tools via `xcrun mcpbridge`
.agents/skills/xcode-mcp/  how to drive that server (the only project-local skill)
styleguide/                agreed symbols and rules; `make mock` redraws the reference renders
tools/axctl.swift          accessibility driver: read the running app, press its controls
```

`project.pbxproj` uses `PBXFileSystemSynchronizedRootGroup`: files added under `opnb3p/` are
compiled without editing the project. Do not hand-add `PBXBuildFile` entries.

## Build, run, test

`make` is the terminal loop; run it with no arguments to list the targets (build, run, test,
analyze, clean). `make test` explains what is missing until the first test target exists.

Use Apple's Xcode MCP (skill `.agents/skills/xcode-mcp/SKILL.md`) for previews and structured
diagnostics: `BuildProject` returns errors with file and line, `RenderPreview` a snapshot.

One builder per iteration — MCP builds land in `~/Library/Developer/Xcode/DerivedData`, make
builds in `.build/`; two builds at once make the result you read ambiguous.

## Verifying UI changes

Two loops, and they answer different questions. **`#Preview` renders states; the live app
answers behaviour.** Check a state you can name with a preview; check what a click, a menu,
focus or a resize does in the running app.

**States — Xcode MCP.** `RenderPreview` takes a project-relative path and a preview index and
returns a PNG path in ~1 s, plus `previewVariantOverrides` for `Color Scheme` and `Contrast`.
Add a `#Preview` naming a state rather than scripting a click sequence to reach it. Snapshot
files are timestamped, so two renders of the same preview in one second overwrite — copy them
out immediately.

**Behaviour — `tools/axctl.swift`.** `make check` rebuilds, relaunches, dumps the tree and
captures the window; `make ui`, `make shot`, `make ax` do one part. Then:

```
.build/axctl find  "id:sound.eq-preset"
.build/axctl select "id:sidebar.sound"     # list row, no focus stolen
.build/axctl press  "id:sound.game-mode"
.build/axctl set    "id:sound.basswave.level" AXValue 7
.build/axctl click  "id:connection.host.0.menu"
.build/axctl adjust "label:1 kHz band" up --times 3   # drag-only controls
.build/axctl wait   "id:sound.eq-preset" --value Custom --timeout 3
```

Rules that keep this working:

- **Select by `id:`, never by position.** A path like `w0.0.0.2.0.1.4` breaks the moment a row
  is added. Every control that can be pressed gets an `AXID` entry and a
  `.accessibilityIdentifier(AXID.…)`; `AXID` is the one place those strings live.
- **Events go to the process, not the screen.** `click` posts with `CGEvent.postToPid` and the
  cursor never moves; selecting a row sets `AXSelectedRows` on its outline. Neither needs the
  app to be frontmost, so verification never interrupts the user.
- **One label per control.** A visible title already names a `Picker`/`Toggle`; adding
  `.accessibilityLabel` with the same words made VoiceOver read `"Strength, Strength"`. Labels
  are only for controls that are otherwise unnamed.
- **No `sleep` when a state can be awaited** — `wait --value` polls instead of guessing.
- Accessibility Inspector: `performAccessibilityAudit()` in an XCUITest target (macOS 14+) runs
  the same checks in CI. The test target does not exist yet; until it does, `make ui` plus a
  read of the labels is the audit.

## Device link

BLE GATT, one vendor service, no pairing:

```
service  0000079A-D102-11E1-9B23-00025B00A5A5
  write  0100079A-D102-11E1-9B23-00025B00A5A5   (write without response)
  notify 0200079A-D102-11E1-9B23-00025B00A5A5   (subscribe first, replies and pushes arrive here)
```

Two facts that shape any connection code: the phone's HeyMelody app holds the vendor channel
when it is near, and a shut lid means the buds' radio is off — not a failed connection. Both are
normal states to show, not errors to retry.

## App icon

`opnb3p/AppIcon.icon` is the source of truth: `icon.json` plus flat SVG layers in `Assets/`, which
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
  Monochrome brightness is derived from the layer colors, so a colored icon goes grey there unless
  the mono fills are set — currently they are not, and clear light is the weakest rendition.
- **The field is measured, not invented.** Default is Apple's own icon paper, `#FFFFFF → #ECECEC`
  (sampled from Safari's `AppIconUpdated.icns` on this machine, identical in Reminders, Photos and
  Preview); dark is neutral `#0C0C0E → #1D1D21`. Both live in `fill-specializations`. The pale body
  is only 1.8:1 against the paper, so at 16–32 px its bottom edge is carried by the lid's shadow
  alone; deepening the body for the light appearance is the known fix if that ever reads too faint.

## Code style

- SwiftUI, with AppKit only where SwiftUI cannot express the platform behaviour.
- One type per file, file named after the type. Views are `struct`, small, `#Preview` included.
- No force-unwraps, no `try!`, no implicitly-unwrapped `!` properties. Failures are values
  (`Result`, an error state in the model), not crashes.
- `@Observable` for model state; no singletons unless the platform requires one (CoreBluetooth
  delegate objects are the usual exception).
- Main isolation is the default (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`). CoreBluetooth
  calls back on the queue you give its `CBCentralManager`: keep the delegate in its own type and
  hop to the main actor, instead of scattering `nonisolated`.
- Accessibility is part of done: labels for icon-only controls, Dynamic Type, keyboard access.
  Every control an agent or test drives also carries `.accessibilityIdentifier(AXID.…)`; a label
  says what it does, an identifier says where it is.
- Symbols and their pairing follow `styleguide/README.md`; a new glyph is added to
  `styleguide/symbols.json` (then `make mock`), not invented inline.
- User-visible text is localizable; use `String(localized:)` once text grows past the skeleton.
- No third-party dependencies without asking first; prefer Apple frameworks.
- Keep the app sandboxed. New capability = new entitlement in `opnb3p.entitlements`, documented here.

## macOS platform expectations (HIG)

- Every command in the menu bar; window resizable; no UI that assumes a fixed size.
- Single window: `CommandGroup(replacing: .newItem)` stays empty until multi-window is a real feature.
- Preferences belong in a `Settings` scene (⌘,), not the main window, once there are any.
- Respect system appearance, accent color, and Reduce Motion.
- Menu bar extra (`MenuBarExtra`) only if the app must be reachable with no window open.

## Decisions

Settled 2026-10-27; revisit only with a reason.

- **Ad-hoc signing, macOS 26.0, `com.s1m0n38.opnb3p`.** A team is needed to distribute; a lower
  deployment target trades API availability for machines this app will not run on.
- **Committed `project.pbxproj`, no XcodeGen.** The synchronized group needs no edits per file;
  generation only pays off with many targets or deterministic CI.
- **Attached Xcode bridge by default, headless for batch runs.** Approval lives in Xcode, so
  attached is where a surprise is visible; headless is for build/test sweeps.
- **Tests arrive with the first model type.** An empty test target is ceremony that runs nothing.
- **The Round 2 shell is the app; the design gallery is gone.** Rounds 1 and 2 were scaffolding:
  R2 was promoted file-per-type into `Model/` and `Views/`, and the gallery, the losing shells and
  the fixture-only `Design/` folder were deleted. Re-adding a variant gallery means re-adding a
  throwaway, not a feature.
- **Only `xcode-mcp` is project-local.** `grilling` and `writing-for-agents` are generic and live
  in `~/.agents/skills/`.

## Commits

Conventional Commits, imperative mood, ≤72 char subject:

```
feat: add device discovery via CoreBluetooth
fix: keep window size when toggling sidebar
chore(mcp): pin xcode bridge exposure
docs: document signing setup
```

One logical change per commit; the body explains *why* when the subject cannot. Never commit
`.build/`, `xcuserdata/`, or `.xcode-skills/`.

## Skills

- `xcode-mcp` (here, `.agents/skills/`) — Apple's Xcode MCP: how to batch tool calls through
  `codemode`, the approval handshake, attached vs headless, the CLI fallback.
- `grilling` (global) — run it before large or ambiguous changes; it turns open decisions into a
  numbered round of questions with recommendations.
- `writing-for-agents` (global) — the rules for writing or pruning a skill, this file, or any doc
  an agent consumes. Read it before adding a skill.
- Apple's own Xcode skills are not vendored: `xcrun agent skills export --output-dir .xcode-skills`
  (gitignored), then read the relevant `SKILL.md`.
