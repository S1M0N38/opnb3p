PROJECT := opnb3p.xcodeproj
SCHEME  := opnb3p
DD      := .build
TESTS   := opnb3pTests

XC := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=macOS,arch=arm64' -derivedDataPath $(DD)

# Icon Composer's renderer. actool validates the package; ictool draws it in every
# appearance, which is the only way to see dark, clear and tinted without the app.
ICTOOL ?= /Applications/Icon Composer.app/Contents/Executables/ictool

.DEFAULT_GOAL := help
.PHONY: help build release run test analyze clean open logs mock icon

help:  ## list targets
	@echo "opnb3p — make <target>"
	@echo
	@awk 'BEGIN{FS=":.*## "} /^[a-z]+:.*## /{printf "  %-8s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

build:  ## Debug build
	@$(XC) -configuration Debug -quiet build
	@echo "built $(DD)/Build/Products/Debug/opnb3p.app"

release:  ## Release build
	@$(XC) -configuration Release -quiet build
	@echo "built $(DD)/Build/Products/Release/opnb3p.app"

run: build  ## build, then launch the app
	@open "$(DD)/Build/Products/Debug/opnb3p.app"

test:  ## run the test suite (nothing to run until a test target exists)
	@xcodebuild -list -project $(PROJECT) | grep -q $(TESTS) || { \
		echo "No $(TESTS) target yet: File → New → Target → Unit Testing Bundle,"; \
		echo "then Product → Scheme → Edit Scheme → Test."; exit 1; }
	@$(XC) -configuration Debug -quiet test -resultBundlePath $(DD)/Test.xcresult
	@echo "results: $(DD)/Test.xcresult"

analyze:  ## static analyzer
	@$(XC) -configuration Debug -quiet analyze
	@echo "analyzer: clean"

clean:  ## delete .build
	@rm -rf $(DD)
	@echo "removed $(DD)"

open:  ## open the project in Xcode
	@open $(PROJECT)

logs:  ## stream the running app's unified log (Ctrl-C to stop)
	@log stream --process opnb3p --level debug --style compact

mock:  ## re-render styleguide/symbols.json to mock-light/dark.png
	@swift styleguide/render.swift

icon:  ## compile AppIcon.icon, then render every appearance
	@rm -rf $(DD)/icon && mkdir -p $(DD)/icon/render
	@xcrun actool opnb3p/AppIcon.icon --compile $(DD)/icon \
		--platform macosx --minimum-deployment-target 26.0 --app-icon AppIcon \
		--output-partial-info-plist $(DD)/icon/partial.plist \
		--output-format human-readable-text
	@sips -s format png $(DD)/icon/AppIcon.icns --out $(DD)/icon/AppIcon.png >/dev/null
	@test -x "$(ICTOOL)" || { \
		echo "Icon Composer not found at $(ICTOOL)"; \
		echo "Xcode > Open Developer Tool > Icon Composer, then retry; or make icon ICTOOL=/path/to/ictool"; \
		exit 1; }
	@for r in Default Dark ClearLight ClearDark TintedLight TintedDark; do \
		"$(ICTOOL)" opnb3p/AppIcon.icon --export-image \
			--output-file $(DD)/icon/render/$$r-512.png --platform macOS --rendition $$r \
			--width 512 --height 512 --scale 1 --design-generation 27 >/dev/null; done
	@for s in 64 32 16; do \
		"$(ICTOOL)" opnb3p/AppIcon.icon --export-image \
			--output-file $(DD)/icon/render/Default-$$s.png --platform macOS --rendition Default \
			--width $$s --height $$s --scale 1 --design-generation 27 >/dev/null; done
	@"$(ICTOOL)" opnb3p/AppIcon.icon --export-image \
		--output-file $(DD)/icon/render/Default-512-gen26.png --platform macOS --rendition Default \
		--width 512 --height 512 --scale 1 --design-generation 26 >/dev/null
	@echo "icons:   $(DD)/icon/AppIcon.png"
	@echo "renders: $(DD)/icon/render/ (all appearances at 512, Default at 64/32/16, gen-26)" 
