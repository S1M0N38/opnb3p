PROJECT := opnb3p.xcodeproj
SCHEME  := opnb3p
DD      := .build
TESTS   := opnb3pTests

XC := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -destination 'platform=macOS,arch=arm64' -derivedDataPath $(DD)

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

icon:  ## compile AppIcon.icon with actool (validates the icon bundle)
	@rm -rf $(DD)/icon && mkdir -p $(DD)/icon
	@xcrun actool opnb3p/AppIcon.icon --compile $(DD)/icon \
		--platform macosx --minimum-deployment-target 26.0 --app-icon AppIcon \
		--output-partial-info-plist $(DD)/icon/partial.plist \
		--output-format human-readable-text
	@sips -s format png $(DD)/icon/AppIcon.icns --out $(DD)/icon/AppIcon.png >/dev/null
	@echo "icons: $(DD)/icon/AppIcon.png" 
