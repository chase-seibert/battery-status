SWIFT_BUILD_DIR := $(CURDIR)/.build
APP_BUNDLE := $(CURDIR)/build/Battery Board.app
APP_CONTENTS := $(APP_BUNDLE)/Contents
APP_EXECUTABLE := $(APP_CONTENTS)/MacOS/BatteryBoard
MACOS_SIGN_IDENTITY ?= Apple Development: chase.seibert@gmail.com (SF6888MKBA)

IOS_PROJECT := BatteryReporter.xcodeproj
IOS_SCHEME := BatteryReporter
IOS_DERIVED_DATA := $(CURDIR)/build/ios
IOS_APP_NAME := BatteryReporter
IOS_BUNDLE_ID := com.cseibert.BatteryBoardReporter
IOS_APP := $(IOS_DERIVED_DATA)/Build/Products/Debug-iphoneos/$(IOS_APP_NAME).app
SIM_DEVICE_NAME ?= iPhone 17 Pro
GENERIC_SIM_DESTINATION := generic/platform=iOS Simulator
DEVICE_ID ?= 00008150-000E41422E40401C
DEVELOPMENT_TEAM ?= 96NAC4VTEN

.PHONY: setup format lint test probe build run sim-build sim-launch phone-build phone-install phone-launch phone-deploy phone-probe clean

setup:
	mkdir -p Resources
	@if [ ! -f Resources/AppIcon.icns ] || [ ! -f BatteryReporter/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png ]; then \
		swift scripts/generate-icon.swift Resources/AppIcon.icns BatteryReporter/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png; \
	fi

format:
	@find Sources Tests BatteryReporter scripts -name '*.swift' -print0 | xargs -0 swift format --in-place

lint: sim-build
	swift build -Xswiftc -warnings-as-errors

test:
	swift test

probe:
	swift run BatteryProbe

build: setup
	swift build -c debug --product BatteryBoard
	mkdir -p "$(APP_CONTENTS)/MacOS" "$(APP_CONTENTS)/Resources"
	cp "$(SWIFT_BUILD_DIR)/debug/BatteryBoard" "$(APP_EXECUTABLE)"
	cp Resources/Info.plist "$(APP_CONTENTS)/Info.plist"
	cp Resources/AppIcon.icns "$(APP_CONTENTS)/Resources/AppIcon.icns"
	codesign --force --deep --sign "$(MACOS_SIGN_IDENTITY)" "$(APP_BUNDLE)"

run: build
	@pkill -x BatteryBoard 2>/dev/null || true
	open "$(APP_BUNDLE)"

sim-build: setup
	xcodebuild \
	  -project $(IOS_PROJECT) \
	  -scheme $(IOS_SCHEME) \
	  -configuration Debug \
	  -destination '$(GENERIC_SIM_DESTINATION)' \
	  -derivedDataPath $(IOS_DERIVED_DATA) \
	  CODE_SIGNING_ALLOWED=NO \
	  build

sim-launch: sim-build
	@set -eu; \
	UDID=$$(xcrun simctl list devices available | awk -F '[()]' -v name="$(SIM_DEVICE_NAME)" '{ display=$$1; sub(/^[[:space:]]+/, "", display); sub(/[[:space:]]+$$/, "", display); if (display == name && $$0 !~ /unavailable/) { print $$2; exit } }'); \
	if [ -z "$$UDID" ]; then \
		echo "No available simulator named $(SIM_DEVICE_NAME)."; \
		xcrun simctl list devices available; \
		exit 1; \
	fi; \
	xcrun simctl boot "$$UDID" >/dev/null 2>&1 || true; \
	xcrun simctl bootstatus "$$UDID" -b; \
	open -a Simulator --args -CurrentDeviceUDID "$$UDID"; \
	xcrun simctl install "$$UDID" "$(IOS_DERIVED_DATA)/Build/Products/Debug-iphonesimulator/$(IOS_APP_NAME).app"; \
	xcrun simctl launch "$$UDID" $(IOS_BUNDLE_ID)

phone-build: setup
	xcodebuild \
	  -project $(IOS_PROJECT) \
	  -scheme $(IOS_SCHEME) \
	  -configuration Debug \
	  -destination 'platform=iOS,id=$(DEVICE_ID)' \
	  -derivedDataPath $(IOS_DERIVED_DATA) \
	  CODE_SIGN_STYLE=Automatic \
	  DEVELOPMENT_TEAM=$(DEVELOPMENT_TEAM) \
	  -allowProvisioningUpdates \
	  -allowProvisioningDeviceRegistration \
	  build

phone-install:
	xcrun devicectl device install app --device $(DEVICE_ID) "$(IOS_APP)"

phone-launch:
	xcrun devicectl device process launch --device $(DEVICE_ID) --terminate-existing $(IOS_BUNDLE_ID)

phone-deploy: phone-build phone-install phone-launch

phone-probe:
	xcrun devicectl device process launch --console --device $(DEVICE_ID) $(IOS_BUNDLE_ID)

clean:
	swift package clean
	rm -rf "$(CURDIR)/build"
