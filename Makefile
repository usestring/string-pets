CC       := clang
ARCHS    ?= -arch arm64 -arch x86_64
WARN     := -Wall -Wextra -Werror
BASE     := -Os $(ARCHS) -mmacosx-version-min=11.0 $(WARN) -Isrc
OBJCFLAGS:= $(BASE) -fobjc-arc
CFLAGS   := $(BASE)
LDFLAGS  := $(ARCHS) -mmacosx-version-min=11.0 -framework Cocoa -framework QuartzCore -dead_strip

ENGINE_M := src/main.m src/pet_engine.m src/pet_window.m src/yarn_ball.m src/window_perch.m \
            src/speech_bubble.m src/resource_monitor.m src/menu_bar.m src/exhaust.m src/dock_bin.m
APP_C    := src/sprites_core_team.c src/sprites_growth_team.c src/pet_quotes.c src/pet_registry.c
STUB_C   := src/test_stub_registry.c
HEADERS  := $(wildcard src/*.h)

ENGINE_O := $(patsubst src/%.m,build/obj/%.o,$(ENGINE_M))
APP_O    := $(patsubst src/%.c,build/obj/%.o,$(APP_C))
STUB_O   := $(patsubst src/%.c,build/obj/%.o,$(STUB_C))

.PHONY: all app test-engine bench package clean

all: app
app: build/StringPets

build/obj/%.o: src/%.m $(HEADERS) | build/obj
	$(CC) $(OBJCFLAGS) -c $< -o $@
build/obj/%.o: src/%.c $(HEADERS) | build/obj
	$(CC) $(CFLAGS) -c $< -o $@
build/obj:
	mkdir -p $@

build/StringPets: $(ENGINE_O) $(APP_O)
	$(CC) $(LDFLAGS) $^ -o $@ && strip -x $@

build/StringPetsTest: $(ENGINE_O) $(STUB_O)
	$(CC) $(LDFLAGS) $^ -o $@

test-engine: build/StringPetsTest
	./build/StringPetsTest --selftest
	./build/StringPetsTest --list
	./build/StringPetsTest --bench $${BENCH_SECONDS:-5} --bench-mode walk
	./build/StringPetsTest --bench $${BENCH_SECONDS:-5} --bench-mode idle
	./build/StringPetsTest --bench $${BENCH_SECONDS:-5} --bench-mode sleep

bench: build/StringPets
	./build/StringPets --bench $${BENCH_SECONDS:-10}

package: app
	./scripts/package_app.sh

clean:
	rm -rf build dist
