BEEBASM := beebasm
SRCS    := $(wildcard src/*.asm)
SSDS    := $(patsubst src/%.asm,build/%.ssd,$(SRCS))

all: $(SSDS)

build/%.ssd: src/%.asm | build
	$(BEEBASM) -i $< -do $@ -boot Code -opt 3

build:
	mkdir -p build

clean:
	rm -rf build

.PHONY: all clean
