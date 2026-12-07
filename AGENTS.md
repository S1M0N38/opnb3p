# AGENTS.md

Guidance for coding agents (pi) working in this repository.

## What this is

`NordBuds` — a macOS app for configuring the **OnePlus Nord Buds 3 Pro** (product `0x064414`):
noise control, EQ, BassWave, gestures, battery, find-my-buds — the settings the HeyMelody
phone app owns on Android, which macOS has no way to reach.

**One model only.** Every byte, option list and quirk is specific to `0x064414` on firmware
`155.155.100`. There is no product abstraction to keep, and no reason to write one. Features
other OnePlus models have (Zen mode, AI Translate, Spotify Tap, GMN) store on this firmware but
never dispatch, so the UI must not offer them: an option list is a fact about this device, not a
guess.

State: **it talks to the buds.** One window, one `Form` with three sections — buds, sound,
gestures — over an `@Observable` `BudsModel` that is the seam between SwiftUI and the wire: every
control's `didSet` writes, and every read lands under `fill` so it is not mistaken for an edit.
Shipped and verified on hardware: noise control (six modes), game mode, auto play/pause, BassWave,
EQ presets plus one custom curve edited in place, gestures, disconnect, find-my-buds, the link
states, and the battery/wear readings with their pushes. The checkout directory is
`~/Developer/projects/NordBuds`; project, target, product and bundle are all `NordBuds`.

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
| Bundle ID | `com.s1m0n38.nordbuds` |
| Signing | ad-hoc (`CODE_SIGN_IDENTITY = "-"`), sandboxed, no team |
| Capabilities | App Sandbox, `com.apple.security.device.bluetooth`, `NSBluetoothAlwaysUsageDescription` |

## Layout

```
NordBuds.xcodeproj/          project (synchronized folder group — new files compile automatically)
Makefile                   the build/run/test loop
NordBuds/
  AppIcon.icon/            app icon source: icon.json + editable SVG layers
  NordBudsApp.swift          @main App, scenes, commands
  NordBuds.entitlements      sandbox + bluetooth
  Assets.xcassets/         asset catalog (the icon is not here; it is AppIcon.icon)
  Model/BudsModel.swift      @Observable editable state; the seam between SwiftUI and the wire
  Model/BudsLink.swift       link states, and the line the banner shows for each
  Model/BudsSession.swift    connect, refresh, and the edit→write switch every control goes through
  Model/BudsReads.swift      the boot read, one command per function (each is also a write's read-back)
  Model/BudsWrites.swift     one function per control: the command, its status byte, and what a refusal means
  Model/BudsPushes.swift     the unsolicited frames: noise mode, battery, wear, case, clock
  Model/BudsSnapshot.swift   the wire's vocabulary: modes, actions, placements, hosts, one measured read
  Model/EQChoice.swift       the preset menu, and the one custom entry
  Model/EQRecord.swift       a stored custom curve: id, name, six bands, and its `0418` payload
  Model/GestureProfile.swift a named set of five gestures for the buds
  Model/ProfileStore.swift   the library on disk: names and action codes, nothing else
  Model/SampleBuds.swift     measured sample snapshots for previews and tests
  Link/Frame.swift           the codec: LEN/PAYLEN asymmetry, acks, replies
  Link/Replies.swift         parsers for each reply and push shape, tested on captures
  Link/BluetoothLink.swift   the session's view of the link: discovery, request/reply, the handshake
  Link/BluetoothLinkDelegate.swift  the CoreBluetooth half: stack callbacks translated, nothing decided
  Views/ContentView.swift    the app's single window: one Form, three sections
  Views/OverviewSection.swift  case, buds, battery rails, per-bud profile, dual connection
  Views/ConnectionSection.swift dual connection switch, paired hosts, add flow
  Views/SoundSection.swift   noise control, listening, BassWave, presets, the six custom bands
  Views/EQCurve.swift        the custom curve, drawn from the six band values
  Views/GesturesSection.swift  the profile library
  Views/LinkBanner.swift     the status line above the sections
  Views/PairDeviceSheet.swift   the case-button pairing steps
  Localizable.xcstrings      String Catalog; empty until someone translates
  Accessibility/AXID.swift   stable identifier for every control an agent or test drives
NordBudsTests/               the model's rules, Swift Testing; no UI
NordBudsUITests/             the accessibility audit, the identifier sweep, the capture lane
.pi/mcp.json               project-scoped MCP: Apple Xcode tools via `xcrun mcpbridge`
.agents/skills/xcode-mcp/  how to drive that server (the only project-local skill)
tools/axctl.swift          accessibility driver: read the running app, press its controls
tools/probe.swift          the BLE probe: scan, connect, send, read, watch (the wire, no UI)
tools/verify.sh            the gate: lines, build, identifiers, tests, capture
docs/wire.md               measured protocol facts for this unit
```

`project.pbxproj` uses `PBXFileSystemSynchronizedRootGroup`: files added under `NordBuds/` are
compiled without editing the project. Do not hand-add `PBXBuildFile` entries.

## Build, run, test

`make` is the terminal loop; run it with no arguments to list the targets (build, run, test,
verify, analyze, clean, probe, logs).`make probe` builds the BLE probe; it is how every wire fact in
`docs/wire.md` was measured and how a disputed one gets settled. `make verify` is the gate and the only command that means "done": line
budget, a warning-free build, every `AXID` resolving in the running app, both test lanes, and a
window capture. `make test` alone is just the two test lanes. The UI lane activates the app —
XCUITest cannot be made invisible — so it is its own step, never run while someone is typing.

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
.build/axctl select "id:sound.eq-preset"     # list row, no focus stolen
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
- Accessibility Inspector: `performAccessibilityAudit()` in `NordBudsUITests` runs the same checks in
  CI. Its handler ignores only what `AuditTests.ignores` names, with the reason. It has already
  caught a real one: a `Toggle` nested inside an `HStack` is found by identifier but has no
  accessibility action, so VoiceOver cannot flip it. Make the control the row.

## Device link

BLE GATT, one vendor service, no pairing:

```
service  0000079A-D102-11E1-9B23-00025B00A5A5
  write  0100079A-D102-11E1-9B23-00025B00A5A5   (write without response)
  notify 0200079A-D102-11E1-9B23-00025B00A5A5   (subscribe first, replies and pushes arrive here)
```

Three facts that shape any connection code, each measured (see `docs/wire.md`): the advertisement
carries **no service UUID**, so a service-filtered scan finds nothing; **two hosts hold the vendor
channel at once**, so a phone running HeyMelody is not a blocker and there is no `busy` state; and a
shut lid makes the buds push `case = 00` and then disconnect on their own — normal, not an error to
retry.

**Three more facts, all paid for in hours.** Connected and subscribed is not talking: a link can
report `notify state true` and swallow every byte, so the app handshakes with one `0100` read after
subscribing and shows "Connection lost" instead of fixtures. Replies are matched on the **command**,
never the sequence number, because this firmware re-stamps its own. And the CoreBluetooth identifier
**rotates** between sessions, so the app scans every time and connects to nothing it remembers.

`docs/wire.md` is the authority for commands, masks and push shapes. When the code and that file
disagree, the file was measured and the code is wrong; when the wire and that file disagree, re-measure
with `make probe` and correct the file.

## App icon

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
- **Symbols pair with a word.** A glyph alone must survive the "recognizable without a
  legend" test, or it gets a `Text` beside it. The design-round `styleguide/` that held
  the agreed set is gone; the rule is what survived it, and the glyphs live in the views.
- User-visible text is localizable; use `String(localized:)` once text grows past the skeleton.
- No third-party dependencies without asking first; prefer Apple frameworks.
- Keep the app sandboxed. New capability = new entitlement in `NordBuds.entitlements`, documented here.

## macOS platform expectations (HIG)

- Every command in the menu bar; window resizable; no UI that assumes a fixed size.
- Single window: `CommandGroup(replacing: .newItem)` stays empty until multi-window is a real feature.
- Preferences belong in a `Settings` scene (⌘,), not the main window, once there are any.
- Respect system appearance, accent color, and Reduce Motion.
- Menu bar extra (`MenuBarExtra`) only if the app must be reachable with no window open.

## Decisions

Settled 2026-10-27; revisit only with a reason.

- **Ad-hoc signing, macOS 26.0, `com.s1m0n38.nordbuds`.** A team is needed to distribute; a lower
  deployment target trades API availability for machines this app will not run on.
- **Committed `project.pbxproj`, no XcodeGen.** The synchronized group needs no edits per file;
  generation only pays off with many targets or deterministic CI.
- **Attached Xcode bridge by default, headless for batch runs.** Approval lives in Xcode, so
  attached is where a surprise is visible; headless is for build/test sweeps.
- **Tests arrive with the first model type.** `NordBudsTests` holds the model's rules and
  `NordBudsUITests` the audit; neither is ceremony, both run under `make test`.
- **`make verify` is the definition of done; line counts are a smoke alarm, not a target.** It
  fails only above 2,600 lines total or 200 in one file, and it counts `Link/` too — that hole is
  how the largest file grew unseen. The per-file number is the rule; the total catches a pile of
  small files that each look innocent. When two shapes tie, take the simpler, more
  idiomatic one even if it is a few lines longer, and delete the abstraction that only existed to
  save characters.
- **Strings are localizable now, translated never (yet).** `Text("literal")` and
  `String(localized:)` are already keys; `Localizable.xcstrings` is the destination. `xcodebuild`
  does not extract into the catalog — Xcode does on ⌘B — so the file stays empty until someone
  opens the project.
- **`styleguide/` is deleted, its one rule is not.** A glyph either reads without a legend or gets
  a word beside it. The symbols themselves live where they are used.
- **The Round 2 shell is the app; the design gallery is gone.** Rounds 1 and 2 were scaffolding:
  R2 was promoted file-per-type into `Model/` and `Views/`, and the gallery, the losing shells and
  the fixture-only `Design/` folder were deleted. Re-adding a variant gallery means re-adding a
  throwaway, not a feature.
- **One custom EQ curve, edited in place.** The buds hold three record slots; the app takes one, creates
  it on first edit, and offers no second. A curve someone made in HeyMelody is therefore *this* curve,
  not another menu row — the alternative was a menu whose rows depend on another app's history.
- **The gesture library lives on disk, keyed by nothing.** The buds own the table in force; the library
  is the user's names and their extra profiles, in `Application Support/NordBuds/profiles.json` as names
  plus action codes. The first read after a cold start replaces the stand-in library wholesale; every
  read after that points each bud at the profile whose rows match and adds one when nothing matches, so
  a bud changed elsewhere shows up as itself instead of being silently renamed.
- **Unknown is not zero.** A case with no battery reading shows "—" with the rail hidden; a stored value
  the app cannot explain is dropped, never turned into a plausible-looking one.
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
