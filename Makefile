SWIFTC ?= xcrun swiftc
PREFIX ?= $(HOME)/.local
export MACOSX_DEPLOYMENT_TARGET = 13.0
COMMON = -swift-version 5 -O -parse-as-library -module-cache-path .build/module-cache
SOURCES := $(wildcard Sources/*.swift)

.build/tegami: $(SOURCES) Makefile
	@mkdir -p .build
	$(SWIFTC) -target $(shell uname -m)-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o $@

# One binary for Apple Silicon and Intel Macs, packaged as the installer expects.
.PHONY: dist install uninstall
dist: $(SOURCES) Makefile
	@mkdir -p .build/universal
	$(SWIFTC) -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/tegami-arm64
	$(SWIFTC) -target x86_64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/tegami-x86_64
	lipo -create .build/universal/tegami-arm64 .build/universal/tegami-x86_64 -output .build/universal/tegami
	codesign --force --sign - .build/universal/tegami
	@rm -rf dist && mkdir -p dist/tegami/bin && cp .build/universal/tegami dist/tegami/bin/
	tar -czf dist/tegami-macos.tar.gz -C dist tegami
	@shasum -a 256 dist/tegami-macos.tar.gz

install: .build/tegami
	mkdir -p "$(PREFIX)/bin"
	cp .build/tegami "$(PREFIX)/bin/tegami"
	@echo "Installed: $(PREFIX)/bin/tegami"

uninstall:
	rm -f "$(PREFIX)/bin/tegami"
