# Build crttest.com, an 8086 .COM for MS-DOS 2.0 and later, with NASM.
#   make          build crttest.com
#   make test     run tests/run.sh under DOSBox-X
#   make clean

NASM   ?= nasm
NFLAGS  = -f bin -Werror

VERSION := $(shell cat VERSION)

FIXTURES = tests/keys.com tests/snap.com tests/err2out.com

all: crttest.com

crttest.com: crttest.asm VERSION
	$(NASM) $(NFLAGS) '-DVERSION="$(VERSION)"' -o $@ crttest.asm

tests/keys.com: tests/keys.asm tests/snap.inc
	$(NASM) $(NFLAGS) -Itests/ -o $@ tests/keys.asm

tests/snap.com: tests/snap.asm tests/snap.inc
	$(NASM) $(NFLAGS) -Itests/ -o $@ tests/snap.asm

tests/err2out.com: tests/err2out.asm
	$(NASM) $(NFLAGS) -o $@ tests/err2out.asm

test: crttest.com $(FIXTURES)
	sh tests/run.sh $(CURDIR)/crttest.com $(CURDIR)/tests

clean:
	rm -f crttest.com $(FIXTURES)

.PHONY: all test clean
