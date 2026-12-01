APP_NAME = SSH Tunnel Manager for macOS
EXEC_NAME = SSHTunnelManager
DIST_DIR = dist
BUNDLE = $(DIST_DIR)/$(APP_NAME).app
RELEASE_BIN = $(DIST_DIR)/$(EXEC_NAME)
ARCHIVE_NAME = $(EXEC_NAME)-macos-arm64.zip
BUILD_NUMBER ?= 1
TARGET_TRIPLE = arm64-apple-macosx13.0
SWIFT_BUILD_ARGS ?= -c release
BUILD_FLAGS = $(SWIFT_BUILD_ARGS) --triple $(TARGET_TRIPLE)

.PHONY: build test bundle package run clean

build:
	swift build $(BUILD_FLAGS)
	mkdir -p "$(DIST_DIR)"
	cp "$$(swift build $(BUILD_FLAGS) --show-bin-path)/$(EXEC_NAME)" "$(RELEASE_BIN)"
	test "$$(lipo -archs "$(RELEASE_BIN)")" = arm64

# Command Line Tools ship Testing.framework outside the default search
# paths. Full Xcode supplies its own paths and must not use the CLT frameworks.
SWIFT_DEVELOPER_DIR := $(shell xcode-select -p)
ifeq ($(notdir $(SWIFT_DEVELOPER_DIR)),CommandLineTools)
CLT_DEV = $(SWIFT_DEVELOPER_DIR)/Library/Developer
TEST_FLAGS = -Xswiftc -F$(CLT_DEV)/Frameworks \
	-Xlinker -F$(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/usr/lib
endif

test:
	swift test --triple $(TARGET_TRIPLE) $(TEST_FLAGS)

bundle: build
	rm -rf "$(BUNDLE)"
	mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources"
	cp "$(RELEASE_BIN)" "$(BUNDLE)/Contents/MacOS/$(EXEC_NAME)"
	cp Resources/AppIcon.icns "$(BUNDLE)/Contents/Resources/"
	cp Resources/Info.plist "$(BUNDLE)/Contents/Info.plist"
ifdef APP_VERSION
	/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $(APP_VERSION)" "$(BUNDLE)/Contents/Info.plist"
endif
	/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(BUILD_NUMBER)" "$(BUNDLE)/Contents/Info.plist"
	codesign --force --sign - "$(BUNDLE)"
	codesign --verify --strict "$(BUNDLE)"

package: bundle
	rm -f "$(DIST_DIR)/$(ARCHIVE_NAME)"
	ditto -c -k --sequesterRsrc --keepParent "$(BUNDLE)" "$(DIST_DIR)/$(ARCHIVE_NAME)"
	cd "$(DIST_DIR)" && shasum -a 256 "$(EXEC_NAME)" "$(ARCHIVE_NAME)" > SHA256SUMS

run: bundle
	open "$(BUNDLE)"

clean:
	swift package clean
	rm -rf "$(DIST_DIR)"
