# AGENTS.md

How to work in this repository. The code is the rest of the answer: types are named after what they
do, one per file, and the comments say *why* a measured thing is what it is.

The repository is `opnb3p` after the product code; the app, product, bundle and module are
**NordBuds**.

## What this is

A macOS app for the **OnePlus Nord Buds 3 Pro** (product `0x064414`, firmware `155.155.100`): noise
control, EQ, BassWave, gestures, battery, find-my-buds — the settings the HeyMelody phone app owns
on Android.

One model only. There is no product abstraction to keep, no reason to write one, and no business
offering a control this firmware does not dispatch: an option list is a fact about this device.

`BudsModel` is the seam. Every control's `didSet` writes; every read lands under `fill` so it is not
mistaken for an edit. `Link/` is the wire, `Model/` the rules, `Views/` SwiftUI and nothing else.

## Build, run, test

```
make              # list targets
make run          # build and launch
make test         # both lanes: model tests, then the accessibility audit
make verify       # the gate — lines, clean build, identifiers, tests, capture
make probe scan   # the BLE probe: the wire with no UI in the way
```

`make verify` is the only command that means done. The UI lane activates the app (XCUITest cannot be
invisible), so it is its own step, never run while someone is typing. Previews render states,
`tools/axctl.swift` answers behaviour — `make ax`, `make shot`, and `axctl press id:…` rather than a
path or a position.

One builder at a time: Xcode's MCP builds into `~/Library/Developer/Xcode/DerivedData`, `make` into
`.build/`. Two at once make the log you read ambiguous.

## Device link

Three measured facts that shape the connection code, each paid for in hours:

- **The advertisement carries no service UUID**, so scan wide and match the name.
- **Two hosts hold the vendor channel at once** — a phone running HeyMelody is not a blocker, and
  there is no `busy` state to model.
- **Subscribed is not talking.** A link can report `notify state true` and swallow every byte, so
  the app reads one capability (`0100`) after subscribing and shows a lost link instead of fixtures.

Two more: replies are matched on the **command**, never the sequence number, because this firmware
re-stamps its own; and the CoreBluetooth identifier **rotates** between sessions, so scan every time
and remember nothing.

`docs/wire.md` is the authority for commands, masks and push shapes. When the code and that file
disagree, the file was measured and the code is wrong; when the wire and the file disagree,
re-measure with `make probe` and correct the file.

## Style

- No force-unwraps, no `try!`, no implicitly unwrapped properties. Failures are values, not crashes.
- `@Observable` for model state. Main isolation is the default; keep CoreBluetooth callbacks in the
  delegate type and let them report, never decide.
- A slider's range is a device fact, so it is passed at the call site — there is no default.
- Unknown is not zero: a reading the app cannot explain is dropped or shown as "—", never guessed.
- Anything an agent or a test drives carries `.accessibilityIdentifier(AXID.…)`; `AXID` is the one
  place those strings live.
- No new capabilities or dependencies without a reason in the commit body.
- Localizable text, but the string catalog is only populated when Xcode extracts it (⌘B).

## The icon

`docs/icon.md` — `actool`/`ictool` behaviour that cost an afternoon to learn.

## Commits

Conventional Commits, imperative mood, ≤72 characters. One logical change per commit; the body
explains *why* when the subject cannot.

```
feat: read the buds instead of a fixture
fix: state every slider's range instead of defaulting to ±10
docs: document signing setup
```

## Settled decisions

Revisit only with a reason.

- **Ad-hoc signed, no Apple developer account, no notarization.** A download is stopped by Gatekeeper
  until the user allows it in System Settings; that is the trade, not a bug to fix.
- **One custom EQ curve, edited in place.** The buds hold three record slots; the app takes one,
  creates it on first edit and offers no second, so a curve made in HeyMelody is *this* curve.
- **The gesture library lives on disk**, keyed by nothing: the buds own the table in force, the file
  holds names plus action codes. The first read after a cold start replaces the stand-in library;
  every read after points each bud at the profile whose rows match, adding one when nothing matches.
- **macOS 26, Apple silicon only.** No Intel build.
- `AGENTS.md` is for the code. User-facing documentation is `README.md`.
