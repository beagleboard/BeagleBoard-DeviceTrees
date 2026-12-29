
DTC ?= dtc
CPP ?= cpp
KERNEL_VERSION ?= $(shell uname -r)

DTCVERSION = $(shell $(DTC) --version | grep ^Version | sed 's/^.* //g')

# Disable noisy checks by default
ifeq ($(findstring 1,$(DTC_VERBOSE)),)
DTC_FLAGS += -Wno-unit_address_vs_reg \
        -Wno-unit_address_format \
        -Wno-avoid_unnecessary_addr_size \
        -Wno-alias_paths \
        -Wno-simple_bus_reg \
        -Wno-unique_unit_address \
        -Wno-pci_device_reg
endif

ifneq ($(findstring 2,$(DTC_VERBOSE)),)
DTC_FLAGS += -Wnode_name_chars_strict \
        -Wproperty_name_chars_strict
endif

ifeq "$(DTCVERSION)" "1.6.1"
DTC_FLAGS += -Wno-interrupt_provider
endif

MAKEFLAGS += -rR --no-print-directory

ALL_ARCHES := $(patsubst src/%,%,$(wildcard src/*))

PHONY += all
all: $(foreach i,$(ALL_ARCHES),all_$(i))

PHONY += clean
clean: $(foreach i,$(ALL_ARCHES),clean_$(i)) clean_bindings

PHONY += install
install: $(foreach i,$(ALL_ARCHES),install_$(i))

# Do not:
# o  use make's built-in rules and variables
#    (this increases performance and avoids hard-to-debug behaviour);
# o  print "Entering directory ...";
MAKEFLAGS += -rR --no-print-directory

# To put more focus on warnings, be less verbose as default
# Use 'make V=1' to see the full commands

ifeq ("$(origin V)", "command line")
  KBUILD_VERBOSE = $(V)
endif
ifndef KBUILD_VERBOSE
  KBUILD_VERBOSE = 0
endif

# Beautify output
# ---------------------------------------------------------------------------
#
# Normally, we echo the whole command before executing it. By making
# that echo $($(quiet)$(cmd)), we now have the possibility to set
# $(quiet) to choose other forms of output instead, e.g.
#
#         quiet_cmd_cc_o_c = Compiling $(RELDIR)/$@
#         cmd_cc_o_c       = $(CC) $(c_flags) -c -o $@ $<
#
# If $(quiet) is empty, the whole command will be printed.
# If it is set to "quiet_", only the short version will be printed. 
# If it is set to "silent_", nothing will be printed at all, since
# the variable $(silent_cmd_cc_o_c) doesn't exist.
#
# A simple variant is to prefix commands with $(Q) - that's useful
# for commands that shall be hidden in non-verbose mode.
#
#       $(Q)ln $@ :<
#
# If KBUILD_VERBOSE equals 0 then the above command will be hidden.
# If KBUILD_VERBOSE equals 1 then the above command is displayed.

ifeq ($(KBUILD_VERBOSE),1)
  quiet =
  Q =
else
  quiet=quiet_
  Q = @
endif

# If the user is running make -s (silent mode), suppress echoing of
# commands

ifneq ($(filter 4.%,$(MAKE_VERSION)),)	# make-4
ifneq ($(filter %s ,$(firstword x$(MAKEFLAGS))),)
  quiet=silent_
endif
else					# make-3.8x
ifneq ($(filter s% -s%,$(MAKEFLAGS)),)
  quiet=silent_
endif
endif

export quiet Q KBUILD_VERBOSE

all_%:
	$(Q)$(MAKE) ARCH=$* all_arch

clean_%:
	$(Q)$(MAKE) ARCH=$* clean_arch

install_arm:
	$(Q)$(MAKE) ARCH=arm install_arch_arm

install_arm64:
	$(Q)$(MAKE) ARCH=arm64 install_arch_arm64

ifeq ($(ARCH),)

ALL_DTS		:= $(shell find src/* -name \*.dts)
ALL_DTSO	:= $(shell find src/* -name \*.dtso)

ALL_DTB		:= $(patsubst %.dts,%.dtb,$(ALL_DTS))
ALL_DTBO	:= $(patsubst %.dtso,%.dtbo,$(ALL_DTSO))

$(ALL_DTB) $(ALL_DTBO): ARCH=$(word 2,$(subst /, ,$@))
$(ALL_DTB) $(ALL_DTBO): FORCE
	$(Q)$(MAKE) ARCH=$(ARCH) $@

else

ARCH_DTS	:= $(shell find src/$(ARCH) -name \*.dts)
ARCH_DTSO	:= $(shell find src/$(ARCH) -name \*.dtso)

ARCH_DTB	:= $(patsubst %.dts,%.dtb,$(ARCH_DTS))
ARCH_DTBO	:= $(patsubst %.dtso,%.dtbo,$(ARCH_DTSO))

src	:= src/$(ARCH)
obj	:= src/$(ARCH)

include scripts/Kbuild.include

cmd_files := $(wildcard $(foreach f,$(ARCH_DTB) $(ARCH_DTBO),$(dir $(f)).$(notdir $(f)).cmd))

ifneq ($(cmd_files),)
  include $(cmd_files)
endif

quiet_cmd_clean    = CLEAN   $(obj)
      cmd_clean    = rm -f $(__clean-files)

dtc-tmp = $(subst $(comma),_,$(dot-target).dts.tmp)

# -MT: cpp would name the target <DTS>.o, and changes in a .dtsi go unnoticed
# -MP: do not fail when an included file has been removed or renamed
dtc_cpp_flags  = -MD -MF $(depfile).pre.tmp -MT $@ -MP -nostdinc	\
                 -Iinclude -I$(src) -Isrc -Itestcase-data	\
                 -undef -D__DTS__

quiet_cmd_dtc = DTC     $@
cmd_dtc = $(CPP) $(dtc_cpp_flags) -x assembler-with-cpp -o $(dtc-tmp) $< ; \
        $(DTC) -@ -O dtb -o $@ -b 0 \
                -i $(src) $(DTC_FLAGS) \
                -d $(depfile).dtc.tmp $(dtc-tmp) ; \
        cat $(depfile).pre.tmp $(depfile).dtc.tmp > $(depfile)

$(obj)/%.dtb: $(src)/%.dts FORCE
	$(call if_changed_dep,dtc)

quiet_cmd_dtco = DTCO    $@
cmd_dtco = $(CPP) $(dtc_cpp_flags) -x assembler-with-cpp -o $(dtc-tmp) $< ; \
        $(DTC) -@ -O dtb -o $@ -b 0 \
                -i $(src) $(DTC_FLAGS) \
                -d $(depfile).dtc.tmp $(dtc-tmp) ; \
        cat $(depfile).pre.tmp $(depfile).dtc.tmp > $(depfile)

$(obj)/%.dtbo: $(src)/%.dtso FORCE
	$(call if_changed_dep,dtco)

PHONY += all_arch
all_arch: $(ARCH_DTB) $(ARCH_DTBO)
	@:

PHONY += install_arch_arm
install_arch_arm: $(ARCH_DTB) $(ARCH_DTBO)
	# install Device Tree
	mkdir -p /boot/dtbs/$(KERNEL_VERSION)/overlays/
	cp src/arm/ti/omap/*.dtb /boot/dtbs/$(KERNEL_VERSION)/ || true
	cp src/arm/overlays/*.dtbo /boot/dtbs/$(KERNEL_VERSION)/overlays || true

PHONY += install_arch_arm64
install_arch_arm64: $(ARCH_DTB) $(ARCH_DTBO)
	# install Device Tree
	cp src/arm64/ti/k3-*.dtb /usr/lib/linux-image-$(KERNEL_VERSION)/ti/ || true
	cp src/arm64/overlays/*.dtbo /usr/lib/linux-image-$(KERNEL_VERSION)/ti/ || true
	cp src/arm64/ti/k3-*.dtb /boot/firmware/ti/ || true
	cp src/arm64/overlays/*.dtbo /boot/firmware/overlays/ || true

RCS_FIND_IGNORE := \( -name SCCS -o -name BitKeeper -o -name .svn -o -name CVS \
                   -o -name .pc -o -name .hg -o -name .git \) -prune -o

PHONY += clean_arch
clean_arch: __clean-files = $(ARCH_DTB) $(ARCH_DTBO)
clean_arch: FORCE
	$(call cmd,clean)
	@find . $(RCS_FIND_IGNORE) \
		\( -name '.*.cmd' \
		-o -name '.*.d' \
		-o -name '.*.tmp' \
		\) -type f -print | xargs rm -f

endif

# Check the device trees against Bindings/
# ---------------------------------------------------------------------------
# Same check as 'make dtbs_check' in the kernel, needs dtschema:
#   https://github.com/devicetree-org/dt-schema
# Like in the kernel, overlays are only built, not checked: a .dtbo can not be
# validated without the base device tree it is applied to.
DT_MK_SCHEMA	?= dt-mk-schema
DT_CHECKER	?= dt-validate
DT_CHECKER_FLAGS ?= $(if $(DT_SCHEMA_FILES),-l $(DT_SCHEMA_FILES),-m)

# Generated files stay out of Bindings/, that directory is synced with --delete
PHONY += clean_bindings
clean_bindings:
	$(Q)rm -rf .dt-bindings

ifneq ($(filter dtbs_check dtbs_check_all,$(MAKECMDGOALS)),)

DT_SCHEMA	:= .dt-bindings/processed-schema.json

# Limit the check with: make dtbs_check DTBS=src/arm64/ti/<board>.dtb
DTBS		?= $(patsubst %.dts,%.dtb,$(shell find src/$(ARCH) -name \*.dts | sort))

# Files with these endings are local additions that never go to mainline and may
# break the binding rules. They are always built, but left out of the check: cpp
# notes the file each line came from, so drop those lines and check the rest.
# Check them too with: make dtbs_check DTS_LOCAL=
DTS_LOCAL	?= -pinmux.dtsi
drop_local	= awk -v local='$(DTS_LOCAL)' ' \
	BEGIN { n = split(local, end) } \
	/^\# [0-9]+ "/ { split($$0, q, "\""); skip = 0; \
		for (i = 1; i <= n; i++) \
			if (substr(q[2], length(q[2]) - length(end[i]) + 1) == end[i]) skip = 1 } \
	!skip'

# Compare content, not dates: a sync keeps the dates of the tree it came from
# and may remove files. A different dtschema version also needs a new schema.
$(DT_SCHEMA).sum: FORCE
	@command -v $(DT_MK_SCHEMA) >/dev/null && command -v $(DT_CHECKER) >/dev/null || { \
		echo "Error: '$(DT_MK_SCHEMA)' or '$(DT_CHECKER)' not found, is dtschema installed and in your PATH?" >&2; \
		exit 1; }
	$(Q)mkdir -p $(@D)
	$(Q){ $(DT_MK_SCHEMA) --version; \
		find Bindings -name '*.yaml' | LC_ALL=C sort | xargs sha256sum; } > $@.tmp
	$(Q)if cmp -s $@.tmp $@; then rm -f $@.tmp; else mv -f $@.tmp $@; fi

$(DT_SCHEMA): $(DT_SCHEMA).sum
	@echo '  SCHEMA  $@ (takes a minute, only when Bindings/ changes)'
	$(Q)find Bindings -name '*.yaml' | LC_ALL=C sort > $@.list
	$(Q)$(DT_MK_SCHEMA) -j @$@.list > $@.tmp
	$(Q)mv -f $@.tmp $@

# One device tree per dt-validate: it carries phandle state over from one file
# to the next, checking several in one go gives bogus errors.
DTBS_CHECK	:= $(addprefix dtbs_check/,$(DTBS))
PHONY += $(DTBS_CHECK)
$(DTBS_CHECK): dtbs_check/%: $(DT_SCHEMA)
	$(Q)$(MAKE) ARCH=$(word 2,$(subst /, ,$*)) $*
	$(Q)mkdir -p .dt-bindings/$(dir $*)
	$(Q)$(drop_local) $(dir $*).$(notdir $*).dts.tmp > .dt-bindings/$*.dts
	$(Q)$(DTC) -q -@ -O dtb -o .dt-bindings/$* -b 0 -i $(dir $*) -i src/$(word 2,$(subst /, ,$*)) \
		.dt-bindings/$*.dts || { \
		echo "Error: $* does not build without its local files ($(DTS_LOCAL))" >&2; exit 1; }
	$(Q)ret=0; out=$$($(DT_CHECKER) $(DT_CHECKER_FLAGS) -s $(DT_SCHEMA) .dt-bindings/$* 2>&1) || ret=$$?; \
	printf '%s\n' '  DTCHECK $*' $${out:+"$$out"} | sed 's|\.dt-bindings/src/|src/|g'; exit $$ret

PHONY += dtbs_check_all
dtbs_check_all: $(DTBS_CHECK)

# Use all cores unless told otherwise with -j
PHONY += dtbs_check
dtbs_check:
	$(Q)$(MAKE) $(if $(filter -j%,$(MAKEFLAGS)),,-j$$(nproc)) dtbs_check_all

endif

# Check the coding style of the board files
# ---------------------------------------------------------------------------
# tools/dt-check-style is an unmodified copy of scripts/dtc/dt-check-style from
# linux-next, update it with tools/sync-linux-next.sh. New code needs to be
# clean in 'relaxed' mode and should have most of 'strict' addressed, see
# Documentation/process/maintainer-soc.rst in the kernel. So everything found in
# DT_STYLE_MODE is shown, but only what 'relaxed' finds is an error.
# Only board files (.dts) are checked, so no local-only -pinmux.dtsi
DT_CHECK_STYLE	?= tools/dt-check-style
DT_STYLE_MODE	?= strict
dt_style_files	= $(if $(DTBS),$(patsubst %.dtbo,%.dtso,$(DTBS:.dtb=.dts)),$(sort \
		  $(shell find src/$(or $(ARCH),arm64) -name \*.dts)))

PHONY += dt_check_style
dt_check_style:
	@ls $(dt_style_files) >/dev/null	# the tool itself ignores missing files
	@echo '  DTSTYLE $(words $(dt_style_files)) files, $(DT_STYLE_MODE) mode'
	$(Q)python3 '$(DT_CHECK_STYLE)' --mode=$(DT_STYLE_MODE) $(dt_style_files) || [ $$? = 1 ]
	$(Q)python3 '$(DT_CHECK_STYLE)' --mode=relaxed $(dt_style_files) 2>/dev/null || { \
		echo "Error: not clean in 'relaxed' mode, see: make dt_check_style DT_STYLE_MODE=relaxed" >&2; \
		exit 1; }

# Fix what is possible without changing the device tree, only on request as it
# makes board files differ from mainline: make dt_fix_style DTBS=...
PHONY += dt_fix_style
dt_fix_style:
	$(if $(DTBS),,$(error Set the board to fix: make dt_fix_style DTBS=src/<ARCH>/<DTS>.dtb))
	+$(Q)MAKE='$(MAKE)' DT_CHECK_STYLE='$(DT_CHECK_STYLE)' tools/dt-fix-style $(dt_style_files)
	@git --no-pager diff -- $(dt_style_files)

help:
	@echo "Targets:"
	@echo "  all:                   Build all device tree binaries for all architectures"
	@echo "  clean:                 Clean all generated files"
	@echo "  install:               Install all generated files (sudo)"
	@echo ""
	@echo "  all_<ARCH>:            Build all device tree binaries for <ARCH>"
	@echo "  clean_<ARCH>:          Clean all generated files for <ARCH>"
	@echo "  install_<ARCH>:        Install all generated files for <ARCH> (sudo)"
	@echo ""
	@echo "  src/<ARCH>/<DTS>.dtb   Build a single device tree binary"
	@echo ""
	@echo "  dtbs_check:            Check the device trees against Bindings/ (needs dtschema)"
	@echo "                         DTBS=src/<ARCH>/<DTS>.dtb: only check these device trees"
	@echo "                         DTS_LOCAL=: include the local-only files ($(or $(DTS_LOCAL),-pinmux.dtsi))"
	@echo "                         DT_SCHEMA_FILES=<text>[:<text>]: only use matching bindings"
	@echo ""
	@echo "  dt_check_style:        Check the coding style of the arm64 board files, or ARCH=<ARCH>"
	@echo "                         DTBS=src/<ARCH>/<DTS>.dtb: only check these board files"
	@echo "                         DT_STYLE_MODE=relaxed: only show what has to be fixed (default: strict)"
	@echo "                         DT_CHECK_STYLE=<file>: use another copy of the script"
	@echo "  dt_fix_style:          Fix whitespace and hex case, and show the changes. Needs DTBS=..."
	@echo ""
	@echo "Architectures: $(ALL_ARCHES)"

PHONY += FORCE
FORCE:

.PHONY: $(PHONY)
