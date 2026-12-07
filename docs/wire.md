# The wire — measured on this unit, not read from a decompiler

Product `0x064414`, firmware left/right `155.155`, case `100.100`. Everything below was run against
the real buds with `tools/probe.swift` (`make probe`) and read back. Where a claim replaces something
the older notes asserted, the old claim is named and marked wrong, so nobody re-learns it.

## Link

```
service  0000079A-D102-11E1-9B23-00025B00A5A5
  write  0100079A-D102-11E1-9B23-00025B00A5A5   write + writeWithoutResponse
  notify 0200079A-D102-11E1-9B23-00025B00A5A5   read + notify
```

- **The advertisement carries no service UUID.** It has the local name `OnePlus Nord Buds 3 Pro`,
  `IsConnectable = 1`, and Microsoft Swift Pair service data on `FE2C`. `scanForPeripherals(withServices:)`
  filtered on `079A` finds nothing — scan wide and match on the name, or on a remembered identifier.
- **Write budget is negotiated, not fixed**: 512 B without response on the link measured here. The older
  note's 242 B was a different Mac. Read `maximumWriteValueLength(for:)` and chunk to it; nothing larger
  than a gesture table needs slicing anyway.
- **Two hosts hold the vendor channel at once.** With HeyMelody connected on the phone, the Mac connected
  and every read answered; `0112` then listed *two* hosts at state `02`. There is no "the phone owns it,
  wait your turn" failure in this configuration. No `busy` link state is warranted.
- **Closing the lid pushes `case = 00`, then the buds disconnect** (`CBError` nil — their choice, not a
  failure). Reopening the lid makes them advertise again immediately.

## Pushes

Subscribe to the notify characteristic and pushes arrive with no registration command. The old note that
`0x0201` is required for pushes is **wrong** on this firmware — it was never needed here.

| Push | Payload | Meaning |
|---|---|---|
| `0204 01` | `count (id, pct)…` | battery, ids 1 left · 2 right · 3 case |
| `0204 02` | `count (id, mask)…` | wear, same ids, mask as `0109` |
| `0204 03` | `<entity> <mask>` | ANC; entity `01` = the mode in force, entity `04` = the live level |
| `0204 05` | `<0\|1>` | game mode changed |
| `0204 06` | host table | a host was added/removed/connected — same layout as `0112` |
| `0500` | `00 00 00 00 00` | the buds want the clock: answer `8500 00 <unix LE32>`, echo the seq |
| `0503` | `01 <feature id> <0\|1>` | a feature switch changed |
| `0504` | `<preset>` | equaliser preset changed |
| `0508` | `<min> <max> <current>` | BassWave changed |

A reply can arrive a second time stamped with the device's own sequence number, unmatched by `(cmd, seq)`
and indistinguishable from a push. Treat unmatched frames as state, not as errors.

## Noise control

`0404 01 01 <mask>` writes it; `010c 01 01` reads it; `0204 03 01 <mask>` announces it.

| Mask | Meaning |
|---|---|
| `01` | off |
| `04` | transparency |
| `40` | Low — "light" in the older notes |
| `20` | Medium |
| `10` | High — "deep" in the older notes |
| `80` | **Auto** |

The phone app's labels were checked from the app itself: **Low → `40`, Medium → `20`, High → `10`**.

- **Auto is real and stored**, shown in the app as "Smart (Mild)". The old note ("`80` is acked but stores
  `40`") misread the mechanism: with Auto engaged, **the read returns the level Auto chose, and only the
  push says `80`**. Read and push are answering different questions.
- **No read exposes Auto.** Selectors `05`–`0f` fall back to `01 01 00`. So on connect the app knows the
  effective level and learns the mode when the first `0204 03` arrives.
- `010c 04 01` is the live level (`40` observed, `20` once). It did **not** escalate under domestic noise
  in a quiet room, so the app should not claim Mild/Moderate/Strong as three substantiated states.
- Invalid masks are **silent no-ops**: `02` is acked, the stored mode does not move, and the push repeats
  the mode already in force. `08` stores `04`. Writes settle asynchronously — read back ~1 s later or
  trust the push, never the ack. `0404 04 …` (write to the live level) is refused with status `01`.
- Reading ANC with **no bud in an ear reports off (`01`)** regardless of the stored mode.

## Equaliser

- `010f` reads the preset, `0406 <preset>` writes it.
- **`0`–`6` round-trip; `7` and above are acked `00` and then ignored** — the stored value does not move.
  A sweep of `00`–`0b` ended at `06` for everything from `07` up.
- The unit was once found storing `08`, which no write accepts. Origin unknown; treat as suspect state
  the app must display rather than crash on.
- A change pushes `0504 <preset>` and `0508 <min> <max> <cur>`.

## A silent link

A connection can report connected, report the notification subscription live, accept writes, and deliver
nothing — measured repeatedly on this unit, with a **242-byte** write budget instead of the negotiated
512 while a fresh process talked normally. So "connected and subscribed" is not evidence of a channel:
the app reads one capability (`0100`) after subscribing and treats silence as a lost link. The
CoreBluetooth identifier also rotates between sessions, which is why nothing is ever cached.

## Custom equaliser

`0122` reads the stored records; `0418` writes one. The payload is the same shape without the leading
count:

```
action · min i8 (−6) · max i8 (+6) · eqId · nameLen · name · bandCount (6) · (freq LE16, dB i8) × 6
```

| Byte | Meaning here |
|---|---|
| `01` | **create** — the device assigns the id and makes it active |
| `02` | **update and select** an existing record |
| `03` | **delete** — the record disappears from `0122` (verified: 3 slots → 2, then → 0) |

- **Three slots on this unit** — it held `desk` (7), `Custom1` (8), `Custom1` (9). A fourth create is
  refused with status `01` and payload `0a`.
- **`010f` reports the active id**, so `>= 7` means a custom record. That is where the mystery `08` from
  the first session came from: a custom curve, not a preset.
- **`0406 <id>` is acked and ignored for anything above `6`** — the only way to make a custom curve active
  is to write the record (`02`). The older note calling `7` "the only accepted eqId" is wrong here; ids are
  assigned by the device.
- Gains are clamped by the app to −6…+6, the range the device enforces.
- With no record stored, `010f` falls back to `3` (Balanced).

## BassWave

- `0124` → `<min i8> <max i8> <current i8>`, measured `f6 0a 00` = −10…+10, current 0.
- `041B <min> <max> <current>` writes it; the value round-trips.
- The on/off switch is **feature `1d`**, not a separate command.

## Feature switches

`010d <count> <id…>` reads many at once; `0403 <id> <0|1>` writes one; `0503 01 <id> <v>` pushes.

| id | Meaning | State here |
|---|---|---|
| `04` | auto play/pause | on |
| `06` | game mode | off |
| `11` | dual connection | on |
| `1d` | BassWave | on |
| `0b` `18` `1a` `1b` `21` | unknown, readable, `1`/`0` | 0,0,1,0,1 |

## Gesture table

`0108` reads `count` then 10 rows of `side · group · action · function`; `0401` writes the whole table
back (ack is one byte), so changing one side means reading all ten rows and sending them back.

The measured table, which the app seeds its profile library from on the first read — a profile showing
actions the buds do not have is the app lying about the hardware:

```
right (02): single=play/pause  double=next  triple=prev  hold=assistant  longhold=none
left  (01): single=none        double=next  triple=prev  hold=ANC cycle  longhold=none
```

## Paired hosts

`0112` → `count` then entries of `mac 6B · len · state · flags · nameLen · name` (`len = 3 + nameLen`).
`state 2` = connected (any link, BLE or audio). `flags bit0` = the host this reply is addressed to.

Measured: `MacBook Air` (connected), `Pixel 8`, `thinkpad`, `ubuntu` — names and addresses in this
repo's fixtures are stand-ins; the record shape and the counts are what was measured.

## Battery and wear

- `0106` → `count (id, value)…`, ids 1 left · 2 right · 3 case. `value & 0x7F` = percent, `0x80` = charging.
  The case reports only while a bud is docked; levels are deciles, not a fine percentage.
- `0109` → `count (id, mask)…`; the mask is a bitfield: `bit0` out of the box · `bit1` in ear · `bit2` lid
  open · `bit3` safe-listen reminder. A bud held in the hand reads `01`; in an ear reads `03`; docked reads
  `00`, and the case reads `04` with the lid open and `00` with it shut.

## Versions

`0105` → `count` then `device, field, value` triples as ASCII. Left and right report `111/155/155`, the case
`111/100/100`. The app's "155.155.100" is a composite of those three rows, not a single field.
