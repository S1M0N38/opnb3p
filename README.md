# NordBuds

Unofficial macOS app for the **OnePlus Nord Buds 3 Pro** — the settings the HeyMelody phone app
owns on Android, which macOS has no way to reach.

[Download the latest release](https://github.com/S1M0N38/opnb3p/releases) · macOS 26 on Apple silicon.

## Install

1. Open the DMG and drag **NordBuds** to Applications.
2. First launch, macOS stops it: allow it in System Settings → Privacy & Security → **Open Anyway**.
   The build is ad-hoc signed, not notarized — there is no Apple developer account behind it.
3. Allow Bluetooth when asked. That prompt comes once per install.

## What it sets

- **Noise control** — Off, Transparency, Low, Medium, High, Auto
- **Equaliser** — the three presets, plus one custom curve you shape in six bands
- **BassWave** — on/off and its level
- **Gestures** — five per bud, in named profiles kept on your Mac
- **Battery** — each bud and the case, with charging and wear state
- **Find my buds**, disconnect, dual connection

## Notes

- **No network access and no telemetry.** The app is sandboxed and holds the Bluetooth entitlement
  and nothing else.
- Measured against product `0x064414` on firmware `155.155.100`. Other firmware may behave
  differently — the protocol notes are in [`docs/wire.md`](docs/wire.md).
- Unofficial, and not affiliated with OnePlus. The repository is named after the product code.

## Build from source

Needs Xcode 27.1 or later, then `make run`. `make verify` is the gate: line budget, a clean build,
every accessibility identifier resolving in the running app, both test lanes, and a window capture.

## License

MIT — see [`LICENSE`](LICENSE).
