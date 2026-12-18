build/meonsan: asm/meonsan.s
	@mkdir -p build
	clang $< -o $@ -framework CoreFoundation -framework IOKit -Wl,-dead_strip
	strip $@

install: build/meonsan
	MEONSAN_BIN=$< MEONSAN_ICON=assets/icon.png sh install.sh

uninstall:
	sh install.sh --uninstall

icon:
	swift assets/make-icon.swift assets/icon.png

bench: build/meonsan
	bench/run.sh

try: build/meonsan
	scripts/try.sh

clean:
	rm -rf build

.PHONY: install uninstall icon bench try clean
