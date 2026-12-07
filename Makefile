PROJECT := NordBuds.xcodeproj
SCHEME  := NordBuds
DD      := .build
TESTS   := NordBudsTests

XC := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=macOS,arch=arm64' -derivedDataPath $(DD)

# Icon Composer's renderer. actool validates the package; ictool draws it in every
# appearance, which is the only way to see dark, clear and tinted without the app.
ICTOOL ?= /Applications/Icon Composer.app/Contents/Executables/ictool

# Compiled once into .build, then instant: the UI driver the agent (and you) use to
# read the running app and press its controls.
AXCTL  := $(DD)/axctl
PROBE  := $(DD)/probe
SHOTS  := $(DD)/shots

.DEFAULT_GOAL := help
.PHONY: help build release run test verify analyze clean open logs icon ax ui shot check sheet probe

help:  ## list targets
	@echo "NordBuds — make <target>"
	@echo
	@awk 'BEGIN{FS=":.*## "} /^[a-z]+:.*## /{printf "  %-8s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

build:  ## Debug build
	@$(XC) -configuration Debug -quiet build
	@echo "built $(DD)/Build/Products/Debug/NordBuds.app"

release:  ## Release build
	@$(XC) -configuration Release -quiet build
	@echo "built $(DD)/Build/Products/Release/NordBuds.app"

run: build  ## build, then launch the app
	@open "$(DD)/Build/Products/Debug/NordBuds.app"

test:  ## run both lanes: model tests, then the audit and capture UI tests
	@rm -rf $(DD)/Test.xcresult
	@$(XC) -configuration Debug -quiet test -resultBundlePath $(DD)/Test.xcresult
	@echo "results: $(DD)/Test.xcresult"

verify:  ## the gate: lines, build, identifiers, tests, capture
	@tools/verify.sh

analyze:  ## static analyzer
	@$(XC) -configuration Debug -quiet analyze
	@echo "analyzer: clean"

clean:  ## delete .build
	@rm -rf $(DD)
	@echo "removed $(DD)"

open:  ## open the project in Xcode
	@open $(PROJECT)

logs:  ## stream the running app's unified log (Ctrl-C to stop)
	@log stream --process NordBuds --level debug --style compact

$(AXCTL): tools/axctl.swift
	@mkdir -p $(DD)
	@swiftc -O -o $(AXCTL) tools/axctl.swift

$(PROBE): tools/probe.swift
	@mkdir -p $(DD)
	@swiftc -O -o $(PROBE) tools/probe.swift

probe: $(PROBE)  ## build the BLE probe: scan | connect | send | read | watch
	@echo "$(PROBE) — scan [sec] | connect [sec] | send <cmd> [payload] | read | watch [sec]"

ax: $(AXCTL)  ## build the accessibility driver
	@echo "$(AXCTL) — tree | find | press | click | set | focus | read | wait | shot"
	@echo "selectors: id: label: label~: role: text:,comma,and"

ui: ax  ## print the running app's accessibility tree
	@$(AXCTL) tree --depth 30

shot: ax  ## capture the running app window to .build/shots/app.png
	@mkdir -p $(SHOTS)
	@$(AXCTL) shot $(SHOTS)/app.png

check: build  ## rebuild, relaunch, dump the tree and capture the window
	@kill `pgrep -f 'NordBuds.app/Contents/MacOS/NordBuds'` 2>/dev/null || true
	@while pgrep -f 'NordBuds.app/Contents/MacOS/NordBuds' >/dev/null; do sleep 0.1; done
	@open $(DD)/Build/Products/Debug/NordBuds.app
	@sleep 2
	@mkdir -p $(SHOTS)
	@$(MAKE) --no-print-directory ax >/dev/null
	@$(AXCTL) tree --depth 3
	@$(AXCTL) shot $(SHOTS)/app.png

sheet:  ## compose PNGs into one labelled grid (make sheet ARGS="out.png 3 600 380 img.png \"label\" ...")
	@swift tools/sheet.swift $(ARGS)

icon:  ## compile AppIcon.icon, then render every appearance
	@rm -rf $(DD)/icon && mkdir -p $(DD)/icon/render
	@xcrun actool NordBuds/AppIcon.icon --compile $(DD)/icon \
		--platform macosx --minimum-deployment-target 26.0 --app-icon AppIcon \
		--output-partial-info-plist $(DD)/icon/partial.plist \
		--output-format human-readable-text
	@sips -s format png $(DD)/icon/AppIcon.icns --out $(DD)/icon/AppIcon.png >/dev/null
	@test -x "$(ICTOOL)" || { \
		echo "Icon Composer not found at $(ICTOOL)"; \
		echo "Xcode > Open Developer Tool > Icon Composer, then retry; or make icon ICTOOL=/path/to/ictool"; \
		exit 1; }
	@for r in Default Dark ClearLight ClearDark TintedLight TintedDark; do \
		"$(ICTOOL)" NordBuds/AppIcon.icon --export-image \
			--output-file $(DD)/icon/render/$$r-512.png --platform macOS --rendition $$r \
			--width 512 --height 512 --scale 1 --design-generation 27 >/dev/null; done
	@for s in 64 32 16; do \
		"$(ICTOOL)" NordBuds/AppIcon.icon --export-image \
			--output-file $(DD)/icon/render/Default-$$s.png --platform macOS --rendition Default \
			--width $$s --height $$s --scale 1 --design-generation 27 >/dev/null; done
	@"$(ICTOOL)" NordBuds/AppIcon.icon --export-image \
		--output-file $(DD)/icon/render/Default-512-gen26.png --platform macOS --rendition Default \
		--width 512 --height 512 --scale 1 --design-generation 26 >/dev/null
	@echo "icons:   $(DD)/icon/AppIcon.png"
	@echo "renders: $(DD)/icon/render/ (all appearances at 512, Default at 64/32/16, gen-26)" 
