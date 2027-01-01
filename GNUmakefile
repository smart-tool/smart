CC      := gcc
MACHINE := $(shell uname -m)
# sdcc isn't a GCC-compatible driver: it has no -dumpmachine (and would
# print its --help text into ARCH/TARGET/TARGET_OS if asked), so detect
# it by name and skip GNU-triple detection entirely for it.
ifneq ($(findstring sdcc,$(CC)),)
  ARCH      := stm8
  TARGET    := sdcc
  TARGET_OS := none
else
  ARCH    := $(shell $(CC) -dumpmachine | cut -f1 -d-)
  # to detect mingw
  TARGET  := $(shell $(CC) -dumpmachine | cut -f3 -d-)
  # GNU triples encode "no OS" as the 2nd component (e.g. arm-none-eabi);
  # together with ARCH==avr (avr-gcc's -dumpmachine is a bare "avr" with
  # no OS component at all) this identifies freestanding/bare-metal
  # targets.
  TARGET_OS := $(shell $(CC) -dumpmachine | cut -f2 -d-)
endif
TIMEOUT_1m := timeout --preserve-status 1m
TIMEOUT_4m := timeout 4m
TIMEOUT_30s := timeout 30s
ifeq (, $(shell command -v timeout))
  TIMEOUT_1m =
  TIMEOUT_4m =
  TIMEOUT_30s =
endif
BINDIR   := bin
# NATIVE=0: no -march=native, for packages that run on other machines
# than the one that built them. CFLAGS from the environment or the
# command line replace the default optimization flags; DEFS keeps the
# -D and other options that the build needs.
NATIVE   ?= 1
DEFS     :=
ALGOSINC := $(wildcard source/algos/include/*.h)
SRCINC   := $(wildcard source/*.h)
ifeq ($(ASAN),1)
  SANITIZE=1
endif
ifneq ($(filter aarch64 arm64,$(ARCH)),)
  CFLAGS  ?= -O3 -Wall
  NON_SSE = source/algos/ssef.c source/algos/simdkr.c
  ALGOSRC := $(filter-out $(NON_SSE),$(wildcard source/algos/*.c))
else
ifneq ($(ARCH),x86_64)
  CFLAGS  ?= -O3 -Wall
  NON_SSE = source/algos/epsm.c source/algos/ssecp.c source/algos/ssef.c source/algos/simdkr.c
  ALGOSRC := $(filter-out $(NON_SSE),$(wildcard source/algos/*.c))
else
  ifeq ($(NATIVE),1)
    CFLAGS ?= -O3 -march=native -mtune=native -Wall -Wfatal-errors
  else
    CFLAGS ?= -O3 -Wall
  endif
  ifeq ($(SANITIZE),1)
    BINDIR = bin/asan
    CFLAGS += -O1 -g -Wextra -fsanitize=address,undefined -fno-sanitize-recover=all
    DEFS += -DBINDIR=\"$(BINDIR)\" -DTESTPROG=\"./test-asan\"
  endif
  ifeq ($(DEBUG),1)
    CFLAGS += -O0 -DDEBUG
  endif
  ifeq ($(FUZZ),1)
    CC = afl-clang-lto
    BINDIR = bin/fuzz
    CFLAGS = -Og -g -Isource/algos -fsanitize=address,undefined -fno-sanitize-recover=all -march=native -mtune=native -DFUZZ
    DEFS += -DBINDIR=\"$(BINDIR)\" -DTESTPROG=\"./test-fuzz\"
  endif
  ALGOSRC := $(wildcard source/algos/*.c)
endif
endif
ifeq ($(ARCH),avr)
  FREESTANDING := 1
endif
ifeq ($(TARGET_OS),none)
  FREESTANDING := 1
endif
ifeq ($(FREESTANDING),1)
  # bare-metal targets have no OS and no full libc: disable the compiler's
  # hosted-environment assumptions, matching the __STDC_HOSTED__==0 checks
  # used throughout source/algos/include/*.h to gate POSIX-only code.
  CFLAGS += -ffreestanding
  ifeq ($(ARCH),avr)
    # avr-gcc targets a bare-metal 8-bit MCU (avr-libc): default to a
    # common Arduino-class device; override via MCU=<device> for others.
    MCU ?= atmega328p
    CFLAGS += -mmcu=$(MCU)
    # algorithms whose preprocessing tables (typically SIGMA*SIGMA or
    # DSIGMA sized) exceed avr-gcc's 32767-byte single-object limit, or
    # whose combined locals overflow SRAM on any AVR device: cannot be
    # built for this target.
    NON_AVR = source/algos/bfs.c source/algos/blim.c source/algos/bmh4.c \
      source/algos/bom2.c source/algos/bql.c source/algos/br.c \
      source/algos/bram3.c source/algos/bram5.c source/algos/bram7.c \
      source/algos/bsdm4.c source/algos/bsdm6.c source/algos/bsdm7.c \
      source/algos/bsdm8.c source/algos/colussi.c source/algos/dfdm.c \
      source/algos/ebom.c source/algos/fbom.c source/algos/fdm.c \
      source/algos/ffs.c source/algos/gg.c source/algos/ildm1.c \
      source/algos/ildm2.c source/algos/jom.c source/algos/kbndm.c \
      source/algos/ksa.c source/algos/ldm.c source/algos/ms.c \
      source/algos/qf72.c source/algos/rcolussi.c source/algos/rf.c \
      source/algos/sbdm.c source/algos/sebom.c source/algos/sfbom.c \
      source/algos/skip4.c source/algos/skip7.c source/algos/skip8.c \
      source/algos/trf.c source/algos/tsw.c source/algos/tvsbs.c \
      source/algos/tvsbs-w2.c source/algos/tvsbs-w4.c source/algos/tvsbs-w6.c \
      source/algos/tvsbs-w8.c source/algos/ww.c source/algos/zt.c
    ALGOSRC := $(filter-out $(NON_AVR),$(ALGOSRC))
  endif
  ifeq ($(ARCH),arm)
    # bare-metal ARM (arm-none-eabi, newlib, no OS): default to a common
    # Cortex-M0 (ARMv6-M) device; override via MCPU=<cpu> for others, e.g.
    # MCPU=cortex-m3 (ARMv7-M). nano.specs/nosys.specs pull in newlib-nano
    # and stub syscalls (_write/_sbrk/...) so printf/malloc link without an
    # OS underneath; every algorithm except the SSE-only simdkr (already
    # excluded above) builds fine since ARM has no AVR-style object-size
    # limit or default SRAM-region enforcement at link time.
    MCPU ?= cortex-m0
    CFLAGS += -mcpu=$(MCPU) -mthumb --specs=nano.specs --specs=nosys.specs
  endif
  ifeq ($(ARCH),stm8)
    # SDCC isn't GCC: -Wall isn't a warning switch here, it's -W(a)ll,
    # i.e. "pass the raw flag 'll' through to the assembler" (SDCC
    # overloads -W<p|a|l><opts> for the preprocessor/assembler/linker),
    # which breaks the assembler invocation; -O3/-ffreestanding are just
    # silently ignored. Reset CFLAGS instead of inheriting them. -mstm8
    # selects the STM8 backend (SDCC has no -mmcu/-mcpu style device
    # selection); __STDC_HOSTED__ must be forced to 0 directly since
    # -ffreestanding is a no-op here.
    CFLAGS := -mstm8 -D__STDC_HOSTED__=0
    # SDCC's minimal libc lacks memmem() (libc1), rejects variable-length
    # arrays (lhc1..8), and crashes on __builtin_ffs (svm0, a GCC-only
    # builtin). The rest are the same class of problem as NON_AVR above:
    # SIGMA*SIGMA/DSIGMA-sized tables that don't fit an 8-bit MCU, except
    # SDCC reports it as either a hard "Cannot allocate variable"/"array
    # is negative" error, or (worse) a pathological multi-minute hang in
    # its register allocator instead of AVR's immediate object-size error.
    NON_STM8 = source/algos/ag.c source/algos/askip.c source/algos/bfs.c \
      source/algos/blim.c source/algos/bm.c source/algos/bmh4.c \
      source/algos/bom2.c source/algos/bql.c source/algos/br.c \
      source/algos/bram3.c source/algos/bram5.c source/algos/bram7.c \
      source/algos/bsdm2.c source/algos/bsdm3.c source/algos/bsdm4.c \
      source/algos/bsdm5.c source/algos/bsdm6.c source/algos/bsdm7.c \
      source/algos/bsdm8.c source/algos/colussi.c source/algos/dbww.c \
      source/algos/dbww2.c source/algos/dfdm.c source/algos/ebom.c \
      source/algos/fbom.c source/algos/fdm.c source/algos/ffs.c \
      source/algos/ft3.c source/algos/gg.c source/algos/ildm1.c \
      source/algos/ildm2.c source/algos/jom.c source/algos/kbndm.c \
      source/algos/kmp.c source/algos/kmpskip.c source/algos/ksa.c \
      source/algos/ldm.c source/algos/lhc1.c source/algos/lhc2.c \
      source/algos/lhc3.c source/algos/lhc4.c source/algos/lhc5.c \
      source/algos/lhc6.c source/algos/lhc7.c source/algos/lhc8.c \
      source/algos/libc1.c source/algos/mp.c source/algos/qf53.c \
      source/algos/qf72.c source/algos/rcolussi.c source/algos/rf.c \
      source/algos/sbdm.c source/algos/sbndmq8.c source/algos/sebom.c \
      source/algos/sfbom.c source/algos/skip4.c source/algos/skip7.c \
      source/algos/skip8.c source/algos/svm0.c source/algos/tbm.c \
      source/algos/trf.c source/algos/tsa.c source/algos/tsa-q2.c \
      source/algos/tso5.c source/algos/tsw.c source/algos/tvsbs.c \
      source/algos/tvsbs-w2.c source/algos/ww.c source/algos/zt.c
    ALGOSRC := $(filter-out $(NON_STM8),$(ALGOSRC))
  endif
  endif

ifneq ($(ASSERT),1)
  ifneq ($(SANITIZE),1)
    ifneq ($(FUZZ),1)
      DEFS += -DNDEBUG
    endif
  endif
endif
ifeq ($(NOSHM),1)
  DEFS += -DNOSHM
endif
ifneq ($(ARCH),$(MACHINE))
  ifeq ($(BINDIR),bin)
    BINDIR = bin/$(ARCH)
    DEFS += -DBINDIR=\"$(BINDIR)\"
  endif
  DRV = qemu-$(ARCH)
else
  # debian nonsense calling linux gnu
  ifneq ($(TARGET),gnu)
    OS := $(shell uname -s | tr A-Z a-z)
    ifeq ($(OS),darwin)
      ifeq ($(shell echo $(TARGET)|cut -c1-6),darwin)
	TARGET=darwin
      endif
    endif
    ifneq ($(TARGET),$(OS))
      ifeq ($(BINDIR),bin)
        BINDIR = bin/$(TARGET)
        DEFS += -DBINDIR=\"$(BINDIR)\"
      endif
      ifeq ($(TARGET),mingw32)
        ALGOSRC := $(filter-out source/algos/libc1.c,$(wildcard source/algos/*.c))
        DRV = wine
      else
	DRV = qemu-$(ARCH)
      endif
    endif
  endif
endif
# make PREFIX=/usr && make PREFIX=/usr DESTDIR=... install: the programs
# look for the algorithms, the texts and smart-test where they are
# installed. Without PREFIX they run in this directory.
PREFIX ?=
ifneq ($(PREFIX),)
  bindir     ?= $(PREFIX)/bin
  libexecdir ?= $(PREFIX)/libexec
  datadir    ?= $(PREFIX)/share
  ifeq ($(BINDIR),bin)
    DEFS += -DBINDIR=\"$(libexecdir)/smart\" -DPKGDATADIR=\"$(datadir)/smart\" \
      -DTESTPROG=\"$(bindir)/smart-test\"
  endif
endif
# the texts that are installed
DATA_DIRS ?= chineseTexts englishTexts frenchTexts genome italianTexts \
  midimusic protein rand2 rand4 rand8 rand16 rand32 rand64 rand128 rand256
ALLSRC  = $(ALGOSRC) $(wildcard source/*.c) $(SRCINC) $(ALGOSINC)
BINS    = $(patsubst source/algos/%,$(BINDIR)/%,$(patsubst %.c,%,$(ALGOSRC)))
ifeq ($(SANITIZE),1)
  TESTBIN = test-asan
  SMARTBIN = smart-asan
  SELECTBIN = select-asan
  HELPERS = $(SMARTBIN) $(TESTBIN) $(SELECTBIN) algocfg compilesm-asan show textgen
else
ifeq ($(FUZZ),1)
  TESTBIN = test-fuzz
  SMARTBIN = smart-fuzz
  SELECTBIN = select
  HELPERS = $(SMARTBIN) $(TESTBIN) $(SELECTBIN) algocfg compilesm-fuzz show textgen
else
  TESTBIN = test
  SMARTBIN = smart
  SELECTBIN = select
  HELPERS = $(SMARTBIN) $(TESTBIN) $(SELECTBIN) algocfg compilesm show textgen 
endif
endif
TESTS := $(shell shuf -n 10 good.lst)
ifeq ($(TESTS),)
  TESTS = hor mp kmp musl1 tbm so ssm qf33 twfr3 fndm
endif
COMPILE = $(CC) -c $(CFLAGS) $(DEFS) $(CPPFLAGS)

ifeq ($(FREESTANDING),1)
# smart/test/select/algocfg/compilesm/show/textgen are host orchestration
# tools (dirent.h, fork/exec, wall-clock timing): they cannot be built or
# run on a freestanding target, so only the algorithm binaries and not the
# good.lst/asan.lst helpers (which require running algocfg) apply.
all: $(BINS)
else
all: $(HELPERS) $(BINS) good.lst asan.lst
endif
.DEFAULT_GOAL := all

DATA_RAND = data/rand2/rand2.txt data/rand4/rand4.txt data/rand8/rand8.txt \
  data/rand16/rand16.txt data/rand32/rand32.txt data/rand64/rand64.txt \
  data/rand128/rand128.txt data/rand256/rand256.txt

# textgen writes all 8 files in a single run; the stamp avoids re-running
# it once per missing file and lets this work under plain POSIX make.
$(DATA_RAND): data/.textgen-stamp
data/.textgen-stamp: textgen
	$(DRV) ./textgen
	@touch $@

ifneq ($(FREESTANDING),1)
$(BINDIR)/hpbm: DEFS += -fopenmp
endif
ifeq ($(ARCH),x86_64)
ifneq ($(NATIVE),1)
# they need SSE4.2 and popcnt: without them they fail (SIGILL) only on
# x86-64 CPUs older than Nehalem (2008), the others run anywhere.
$(BINDIR)/epsm $(BINDIR)/ssecp: DEFS += -msse4.2 -mpopcnt
endif
endif

$(BINDIR)/%: source/algos/%.c $(ALGOSINC) GNUmakefile
	@test -d $(BINDIR) || mkdir -p $(BINDIR)
	$(CC) $(CFLAGS) $(DEFS) $(CPPFLAGS) $< -o $@ $(LDFLAGS)
./%-fuzz: source/%.c $(SRCINC) source/algos/include/shmids.h GNUmakefile
	$(CC) $(CFLAGS) $(DEFS) $(CPPFLAGS) -DFUZZ $< -std=gnu99 -o $@ $(LDFLAGS) -lm
./%-asan: source/%.c $(SRCINC) source/algos/include/shmids.h GNUmakefile
	$(CC) $(CFLAGS) $(DEFS) $(CPPFLAGS) $< -std=gnu99 -o $@ $(LDFLAGS) -lm
./%: source/%.c $(SRCINC) source/algos/include/shmids.h GNUmakefile
	$(CC) $(CFLAGS) $(DEFS) $(CPPFLAGS) $< -std=gnu99 -o $@ $(LDFLAGS) -lm
$(SELECTBIN): source/selectAlgo.c $(SRCINC) GNUmakefile
	$(CC) $(CFLAGS) $(DEFS) $(CPPFLAGS) $< -o $@ $(LDFLAGS)
verify/%.vfy: source/algos/%.c $(ALGOSINC) algocfg GNUmakefile
	b=`basename $@ .vfy`; echo -n "cmd="; ./algocfg $$b cbmc; \
	  cmd=`./algocfg $$b cbmc`; \
	  echo $$cmd $(CBMC_ARGS) $< > $@; \
	  $$cmd $(CBMC_ARGS) $< 2>&1 | tee -a $@
	if grep UNSATISFIABLE $@ >/dev/null; then \
	  echo | tee -a $@; b=`basename $@ .vfy`; \
	  echo goto-analyzer -Isource/algos -DCBMC --verify --recursive-interprocedural source/algos/$$b.c | tee -a $@; \
	  goto-analyzer -Isource/algos -DCBMC --verify --recursive-interprocedural source/algos/$$b.c | tee -a $@; \
          $(MAKE) verify/$$b.vfy-trace; \
	fi
CMBC_TRACE_ARGS = --trace --reachability-slice-fb
verify/%.vfy-trace: source/algos/%.c $(ALGOSINC) algocfg GNUmakefile
	b=`basename $@ .vfy-trace`; echo -n "cmd="; ./algocfg $$b cbmc; \
	  cmd=`./algocfg $$b cbmc`; \
	  echo $$cmd $(CMBC_TRACE_ARGS) $(CBMC_ARGS) $< > $@; \
	  $$cmd $(CMBC_TRACE_ARGS) $(CBMC_ARGS) $< 2>&1 | tee -a $@
	if grep UNSATISFIABLE $@ >/dev/null; then \
	  echo | tee -a $@; b=`basename $@ .vfy`; \
	  echo goto-analyzer -Isource/algos -DCBMC --verify --recursive-interprocedural source/algos/$$b.c | tee -a $@; \
	  goto-analyzer -Isource/algos -DCBMC --verify --recursive-interprocedural source/algos/$$b.c | tee -a $@; \
	fi

.PHONY: check clean all lint verify check-verify verify-trace fmt cppcheck clang-tidy fuzz install
.PHONY: dist release-check release
# make dist VERSION=26.12: the sources of HEAD as smart-VERSION.tar.gz and
# .tar.xz, and smart-VERSION-clean.tar.xz, the source of the packages:
# without the Files-Excluded of pkg/debian/copyright.
VERSION ?= $(shell git describe --tags --abbrev=0)
DISTVER = $(patsubst v%,%,$(VERSION))
DIST_EXCLUDE = $(shell sed -n '/^Files-Excluded:/,/^$$/{s/^Files-Excluded://;p}' pkg/debian/copyright)
dist:
	@if test -n "$$(git status --porcelain --untracked-files=no)"; then \
	  echo 'make dist: uncommitted changes, which the archives of HEAD would not have' >&2; \
	  exit 1; \
	fi
	rm -rf smart-$(DISTVER)
	git archive --prefix=smart-$(DISTVER)/ -o smart-$(DISTVER).tar.gz HEAD
	git archive --prefix=smart-$(DISTVER)/ HEAD | xz -T0 > smart-$(DISTVER).tar.xz
	git archive --prefix=smart-$(DISTVER)/ HEAD | tar x
	cd smart-$(DISTVER) && rm -rf $(DIST_EXCLUDE)
	tar cf - smart-$(DISTVER) | xz -T0 > smart-$(DISTVER)-clean.tar.xz
	rm -rf smart-$(DISTVER)

# Check a release can be cut, without tagging or pushing: clean signed
# master, NEWS dated today, free tag, the dist archives, a package-like
# build and install of the clean one, GPG key and gh login, and on Fedora
# a dry run of the packages (pkg/releaser.sh --local). See
# tools/release-check.sh.
# Usage: make release-check VERSION=26.12
release-check: dist
	tools/release-check.sh $(DISTVER)

# Cut and publish a signed release: release-check, then
# tools/mk-release.sh tags, pushes, waits for CI (a macOS job without a
# runner or over its timeout does not stop it), signs the archives and
# creates the GitHub release with the NEWS section. Then the Fedora and
# Debian packages of it are built and published by pkg/releaser.sh
# $(RELEASER_FLAGS), on Fedora only, where it runs.
# Usage: make release VERSION=26.12
RELEASER_FLAGS ?= --koji --mentors
release: release-check
	tools/mk-release.sh $(DISTVER)
	@grep -qs '^ID=fedora$$' /etc/os-release || echo "packages not built, on Fedora only: pkg/releaser.sh $(RELEASER_FLAGS) $(DISTVER)"
	@! grep -qs '^ID=fedora$$' /etc/os-release || pkg/releaser.sh $(RELEASER_FLAGS) $(DISTVER)
# also after make PREFIX=...: the programs of this directory, before install
CHECK_ENV = SMART_BINDIR=$(BINDIR) SMART_DATADIR=. SMART_TEST=./$(TESTBIN)
check: all $(DATA_RAND)
	@-cp algorithms.lst algorithms.lst.bak
	$(CHECK_ENV) $(DRV) ./$(SELECTBIN) -all
	$(CHECK_ENV) $(DRV) ./$(SELECTBIN) -which | grep br
	-cp $(BINDIR)/br $(BINDIR)/br1
	$(CHECK_ENV) $(DRV) ./$(SELECTBIN) -add br1
	-rm $(BINDIR)/br1
	$(CHECK_ENV) $(DRV) ./$(SELECTBIN) -none $(TESTS)
	$(CHECK_ENV) $(DRV) ./$(SMARTBIN) -text rand4:rand32 -plen 2:4:16
	$(CHECK_ENV) $(DRV) ./$(SMARTBIN) -simple abab chbjhxsscsjndwkjnjdnwelabakdlkewdkklewlkdewlkdnewknabdewab
	for t in $(TESTS); do echo $$t -nv; $(CHECK_ENV) $(DRV) ./$(TESTBIN) $$t -nv; done
	for t in $(TESTS); do echo $$t -nv rand2 2; $(CHECK_ENV) $(DRV) ./$(TESTBIN) $$t -nv rand2 2; done
	$(CHECK_ENV) $(DRV) ./$(SELECTBIN) -all
	@-test -f algorithms.lst.bak && mv algorithms.lst.bak algorithms.lst

# smart, smart-test, smart-select and smart-show in bindir, the algorithms
# in libexecdir/smart, the texts in datadir/smart/data.
install: $(HELPERS) $(BINS) $(DATA_RAND)
	@test -n "$(PREFIX)" || { echo "make PREFIX=/usr/local first: the programs must know where they are installed" >&2; exit 1; }
	install -d $(DESTDIR)$(bindir) $(DESTDIR)$(libexecdir)/smart $(DESTDIR)$(datadir)/smart/data
	install -m 755 $(SMARTBIN) $(DESTDIR)$(bindir)/smart
	install -m 755 $(TESTBIN) $(DESTDIR)$(bindir)/smart-test
	install -m 755 $(SELECTBIN) $(DESTDIR)$(bindir)/smart-select
	install -m 755 show $(DESTDIR)$(bindir)/smart-show
	install -m 755 $(BINS) $(DESTDIR)$(libexecdir)/smart
	for d in $(DATA_DIRS); do \
	  test -d data/$$d || continue; \
	  install -d $(DESTDIR)$(datadir)/smart/data/$$d && \
	  install -m 644 data/$$d/* $(DESTDIR)$(datadir)/smart/data/$$d || exit 1; \
	done
lint: algocfg cppcheck clang-tidy sanitizer.log
# for newer cppcheck
#CPPCHECK_ARGS="-j4 --enable=warning,portability --inline-suppr --check-level=exhaustive"
CPPCHECK_ARGS = -j4 --enable=warning,portability --inline-suppr
cppcheck:
	cppcheck $(CPPCHECK_ARGS) source/*.c source/algos/*.c
compile_commands.json: GNUmakefile
	+$(MAKE) clean
	bear -- $(MAKE)
clang-tidy.log: compile_commands.json $(ALLSRC)
	clang-tidy source/*.c source/algos/*.c | sed -e"s,$$PWD/,," | tee clang-tidy.log
clang-tidy: clang-tidy.log
sanitizer.log: $(ALLSRC)
	-rm -f sanitizer.log 2>/dev/null
	-./sanitizer.sh 2>sanitizer.log
tests.lst: $(ALLSRC)
	for t in `cat algos.lst`; do ./test "$$t"; done | tee $@
tests-asan.lst: $(ALLSRC)
	+$(MAKE) ASAN=1
	for t in `cat algos.lst`; do ./test-asan "$$t"; done | tee $@
good.lst: algocfg
	./algocfg good | tr ' ' '\n' >$@
asan.lst: algocfg
	./algocfg good 0 | perl -nle'%bad=map{$$_=>1}split/ /;for(split/ /,qx"./algocfg asan"){print $$_ if $$_ ne "\n" and !$$bad{$$_}}' >$@

ifeq (esbmc, $(CBMC))
CBMC_ARGS = -Isource/algos -DCBMC -DESBMC
else
CBMC_ARGS = -Isource/algos -DCBMC --bounds-check --pointer-check --memory-leak-check \
  --div-by-zero-check --signed-overflow-check --unsigned-overflow-check   \
  --pointer-overflow-check --conversion-check --undefined-shift-check     \
  --float-overflow-check --nan-check --enum-range-check
endif
#CBMC_VERSION := $(shell cbmc --version | cut -c1-3)
#CBMC_ARGS += $(shell if test "`echo "$$CBMC_VERSION >= 5.13" | bc`" = 1; then \
#	echo "--pointer-primitive-check"; fi)
# cbmc 5.12.1: --pointer-primitive-check
# UNSATISFIABLE: passes, but needs more depth or builtins (nested loops => memset)
FAIL_VERIFY    = $(shell test -x ./algocfg && ./algocfg VFY_FAIL)
TIMEOUT_VERIFY = $(shell test -x ./algocfg && ./algocfg VFY_TIMEOUT)
NON_CBMC_SRC   = $(addsuffix .c, $(addprefix source/algos/,$(TIMEOUT_VERIFY)))
verify: verify/verify.log
verify/verify.log: $(ALGOSRC) $(ALGOSINC) algocfg GNUmakefile
	for c in $(ALGOSRC); do \
	  echo $$c; b=`basename $$c .c`; ./algocfg $$b cbmc; cmd=`./algocfg $$b cbmc`; \
	  echo $$cmd $(CBMC_ARGS) $$c; \
	  $$cmd $(CBMC_ARGS) $$c || \
            (echo $$cmd $(CBMC_ARGS) "$$c FAILED"; \
	    test $(( `./algocfg $$b VFY_FAIL` + `./algocfg $$b VFY_TIMEOUT` )) -gt 0 || exit 1); \
	done | tee verify/verify.log
	for b in `./algocfg UNSATISFIABLE` `./algocfg VFY_TIMEOUT`; do \
	  echo goto-analyzer -DCBMC --verify --recursive-interprocedural source/algos/$$b.c; \
	  goto-analyzer -DCBMC --verify --recursive-interprocedural source/algos/$$b.c; \
	done | tee -a verify/verify.log;
check-verify: algocfg GNUmakefile
	for c in $(addsuffix .c, $(addprefix source/algos/,$(filter-out $(TIMEOUT_VERIFY),$(TESTS)))); \
	do \
	  echo $$c; b=`basename $$c .c`; ./algocfg $$b cbmc; \
	  cmd=`./algocfg $$b cbmc`; \
	  echo $$cmd $(CBMC_ARGS) $$c; \
	  $$cmd $(CBMC_ARGS) $$c || \
            (echo $$cmd $(CBMC_ARGS) "$$c FAILED"; \
	     test $(( `./algocfg $$b VFY_FAIL` + `./algocfg $$b VFY_TIMEOUT` )) -gt 0 || exit 1); \
	done
# prints the violations
verify-trace: verify/trace.log
verify/trace.log: algocfg $(addsuffix .c, $(addprefix source/algos/,$(FAIL_VERIFY))) $(ALGOSINC) GNUmakefile
	for c in $(addsuffix .c, $(addprefix source/algos/,$(FAIL_VERIFY))); do \
	  echo $$c; b=`basename $$c .c`; ./algocfg $$b cbmc; \
	  cmd=`./algocfg $$b cbmc`; \
	  echo $$cmd --trace $(CBMC_ARGS) $$c; \
	  $$cmd --trace $(CBMC_ARGS) $$c || \
            (echo $$cmd --trace $(CBMC_ARGS) " $$c FAILED"; \
	     test $(( `./algocfg $$b VFY_FAIL` + `./algocfg $$b VFY_TIMEOUT` )) -gt 0 || exit 1); \
	done | tee verify/trace.log
fuzz: test-fuzz algocfg data/rand16/rand16.txt GNUmakefile
	-@test -d data/fuzz || \
	  (mkdir data/fuzz; \
	   for m in `seq 2 2 32`; do \
	     cut -c1-$$m <data/rand16/rand16.txt > data/fuzz/rand16-$$m.txt; \
	   done)
	echo '!#/bin/sh' >fuzz.sh
	-for c in $(ALGOSRC); do \
	  b="`basename $$c .c`"; echo $(MAKE) $$b.fuzz >>fuzz.sh; \
	done; chmod +x fuzz.sh; sh ./fuzz.sh
%.fuzz: algocfg source/algos/%.c $(ALGOSINC) GNUmakefile
	b=`basename $@ .fuzz`; \
	  $(MAKE) FUZZ=1 bin/fuzz/$$b; \
	  $(TIMEOUT_1m) afl-fuzz -i data/fuzz -o fuzz/$$b -- bin/fuzz/$$b; \
	  for c in fuzz/$$b/default/crashes/id\:*; do \
	    if [ -n "$c" ]; then xxd -i $c fuzz/$$b/id$(basename "$c" | cut -c4-9).h; fi; \
	  done; \
	  ps xw|grep 'bin/[f]uzz' |cut -c1-8|xargs kill -9
.PHONY: fuzz-repro
fuzz-repro:
	@for i in fuzz/*/default/crashes/id*; do \
	  default=$$(dirname $$(dirname "$$i")); algo=$$(basename $$(dirname "$$default")); data="$$default/data.t"; \
	  if [ "$$algo" = musl ]; then echo "SKIP $$i (strstr does not support NUL)"; continue; fi; \
	  if [ ! -s "$$data" ]; then echo "SKIP $$i (empty reproduction text)"; continue; fi; \
	  if ./fuzz-repro.sh "$$i"; then echo -e "\033[31;1;4mFAIL\033[0m not repro"; \
	    rm -f "$$i"; else echo -e "\033[32;1;4mREPRO\033[0m"; fi; done

# emacs flymake-mode
check-syntax:
	test -n "$(CHK_SOURCES)" && \
	  $(COMPILE) -Wextra -o /dev/null -S $(CHK_SOURCES)
.PHONY: check-syntax
fmt:
	clang-format -i `find source -name \*.c -o -name \*.h`
clean:
	-rm -f $(BINS) $(HELPERS) 2>/dev/null
TAGS: $(ALLSRC)
	-rm -f TAGS 2>/dev/null
	find . \( -name \*.c -o -name \*.h \) -exec etags -a --language=c \{\} \;
