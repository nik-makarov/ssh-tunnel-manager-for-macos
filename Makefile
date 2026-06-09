APP_NAME = SSH Tunnel Manager for macOS
EXEC_NAME = SSHTunnelManager
DIST_DIR = dist
BUNDLE = $(DIST_DIR)/$(APP_NAME).app
ARM64_BIN = .build/arm64-apple-macosx/release/$(EXEC_NAME)
X86_64_BIN = .build/x86_64-apple-macosx/release/$(EXEC_NAME)
RELEASE_BIN = $(DIST_DIR)/$(EXEC_NAME)

.PHONY: build test bundle run clean

# Universal binary without Xcode: Command Line Tools cannot do a combined
# --arch arm64 --arch x86_64 build (needs xcbuild), so build per-arch
# triples and merge with lipo.
build:
	swift build -c release --triple arm64-apple-macosx13.0
	swift build -c release --triple x86_64-apple-macosx13.0
	mkdir -p $(DIST_DIR)
	lipo -create "$(ARM64_BIN)" "$(X86_64_BIN)" -output "$(RELEASE_BIN)"

# Command Line Tools ship Testing.framework outside the default search
# paths, so swift test needs explicit framework and rpath flags.
CLT_DEV = /Library/Developer/CommandLineTools/Library/Developer
TEST_FLAGS = -Xswiftc -F$(CLT_DEV)/Frameworks \
	-Xlinker -F$(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/Frameworks \
	-Xlinker -rpath -Xlinker $(CLT_DEV)/usr/lib

test:
	swift test $(TEST_FLAGS)

bundle: build
	rm -rf "$(BUNDLE)"
	mkdir -p "$(BUNDLE)/Contents/MacOS"
	cp "$(RELEASE_BIN)" "$(BUNDLE)/Contents/MacOS/$(EXEC_NAME)"
	cp Resources/Info.plist "$(BUNDLE)/Contents/Info.plist"
	codesign --force --sign - "$(BUNDLE)"

run: bundle
	open "$(BUNDLE)"

clean:
	swift package clean
	rm -rf $(DIST_DIR)
