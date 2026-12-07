#!/usr/bin/env bash
#
# The gate. Everything the repo claims about itself, checked by running it.
#
#   1. line budget, per file and in total
#   2. build, with warnings treated as failures
#   3. every control an agent or a test drives still answers to its AXID
#   4. the model tests and the accessibility audit
#   5. a window capture, as the record of what was on screen
#
# Appearance captures (light, increased contrast) are not here: the system
# appearance cannot be overridden from `open`, so those come from #Preview
# variants, which is the channel that can change it.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

APP=(NordBuds/Model/*.swift NordBuds/Views/*.swift NordBuds/Link/*.swift NordBuds/NordBudsApp.swift NordBuds/Accessibility/*.swift)
# A smoke alarm, not a target: the point is to catch sprawl, never to hit a number.
# Prefer the simple, idiomatic version even when it is a few lines longer.
# The per-file ceiling is the rule; the total catches a pile of small files that each look innocent.
# 26 files at 200 would allow 5200, so 2600 is an average of 100 — enough headroom to work, not to sprawl.
TOTAL_CEILING=2600
FILE_CEILING=200
fail=0

say() { printf '\n\033[1m%s\033[0m\n' "$1"; }
bad() { printf '  \033[31m✗ %s\033[0m\n' "$1"; fail=1; }
ok()  { printf '  \033[32m✓\033[0m %s\n' "$1"; }

say "lines"
total=0
for f in "${APP[@]}"; do
    n=$(wc -l < "$f" | tr -d ' ')
    total=$((total + n))
    [ "$n" -le "$FILE_CEILING" ] || bad "$f: $n > $FILE_CEILING, split it"
done
largest=$(wc -l "${APP[@]}" | sort -rn | sed -n 2p | awk '{print $2" ("$1")"}')
if [ "$total" -le "$TOTAL_CEILING" ]; then
    ok "app $total lines, largest $(basename "$largest")"
else
    bad "app $total > $TOTAL_CEILING — this is the old mess again"
fi

say "build"
if make build >/tmp/NordBuds-build.log 2>&1; then
    if grep -q 'warning:' /tmp/NordBuds-build.log; then
        grep 'warning:' /tmp/NordBuds-build.log | head -5
        bad "build produced warnings"
    else
        ok "clean"
    fi
else
    tail -20 /tmp/NordBuds-build.log
    bad "build failed"
fi

say "identifiers"
make ax >/dev/null 2>&1
pkill -f 'NordBuds.app/Contents/MacOS/NordBuds' 2>/dev/null
while pgrep -f 'NordBuds.app/Contents/MacOS/NordBuds' >/dev/null; do sleep 0.1; done
open -g .build/Build/Products/Debug/NordBuds.app
sleep 3
# Static identifiers straight out of AXID.swift, plus the parameterised families
# whose runtime names a grep cannot write.
ids=$(grep -oE '^ +static let [a-zA-Z]+ = "[^"]+"' NordBuds/Accessibility/AXID.swift \
      | sed -E 's/.*= "([^"]+)"/\1/' | sort -u)
# These exist only in some states: the add row hides when both links are taken,
# the banner hides while the link is live. A state catalog test covers them later.
conditional="connection.add-device link.notice link.retry"
ids="$ids
overview.profile.left
overview.profile.right
connection.host.0.menu
gestures.profile.0.name
gestures.profile.0.delete
gestures.profile.0.step.single-tap"
missing=0
for id in $ids; do
    case " $conditional " in *" $id "*) continue ;; esac
    if ! .build/axctl find "id:$id" >/dev/null 2>&1; then
        bad "no control answers to $id"
        missing=$((missing + 1))
    fi
done
[ "$missing" -eq 0 ] && ok "$(echo "$ids" | wc -l | tr -d ' ') identifiers resolve"

say "tests"
rm -rf .build/Verify.xcresult
if xcodebuild -project NordBuds.xcodeproj -scheme NordBuds -destination 'platform=macOS,arch=arm64' \
        -derivedDataPath .build -configuration Debug test \
        -resultBundlePath .build/Verify.xcresult >/tmp/NordBuds-test.log 2>&1; then
    model=$(grep -oE 'Test run with [0-9]+ tests' /tmp/NordBuds-test.log | tail -1)
    ui=$(grep -oE 'Executed [0-9]+ tests, with [0-9]+ failures' /tmp/NordBuds-test.log | tail -1)
    ok "${model:-model tests} · ${ui:-UI tests}"
else
    grep -E '(error:|✘ Test)' /tmp/NordBuds-test.log | grep -v 'linkd.autoShortcut' | head -10
    bad "tests failed"
fi

say "capture"
open -g .build/Build/Products/Debug/NordBuds.app
sleep 2
mkdir -p .build/shots
if .build/axctl shot .build/shots/verify.png >/dev/null 2>&1; then
    ok ".build/shots/verify.png"
else
    bad "could not capture the window"
fi

say "result"
if [ "$fail" -eq 0 ]; then
    printf '  \033[32m%s\033[0m\n' "green"
else
    printf '  \033[31m%s\033[0m\n' "red — see above"
fi
exit "$fail"
