SOURCE_DATE_EPOCH ?= $(or $(shell git log -1 --format=%ct 2>/dev/null),0)
export SOURCE_DATE_EPOCH

ifneq ($(filter-out breadbox,$(APP)),)
$(error APP=$(APP) no longer exists: PSX3D is retired, plain make builds BreadBox)
endif
include apps/breadbox.mk
.DEFAULT_GOAL := all


all: app

SDK_CHECK ?= 1
sdk-check:
	@python3 tools/build/toolchain.py check --abi
ifeq ($(SDK_CHECK),1)
core: sdk-check
endif

host-tests:
	bash tools/build/host-tests.sh

ifneq ($(filter-out split,$(PICA_LAYOUT)),)
$(error Only the validated split renderer layout is supported)
endif
export PICA_LAYOUT_CFLAGS := -DPICA_LAYOUT_SPLIT

ifeq ($(BB_DISC_TIMING),1)
export EXTRA_DEFS += -DBB_DISC_TIMING
export CFLAGS_LAST += -DBB_DISC_TIMING
endif

EXTERN_SYMS := psx3d_depth_get psx3d_depth_frame psx3d_overlay_get psx3d_ov_seq psx3d_set_strength \
	psx3d_right_get psx3d_stats psx3d_set_half3d psx3d_prof_t psx3d_prof_c psx3d_prof_on new_dynarec_print_stats \
	psx3d_irq_t psx3d_irq_c CdromId
EXTERN_SYMS += CdromExeHash psx3d_widescreen_hook psx3d_widescreen_state_hook psx3d_patch_clear
EXTERN_SYMS += Mcd1Data Mcd2Data psx3d_clip_prepare padAnalogMode padToggleAnalog
EXTERN_SYMS += SaveFuncs LoadMcd Config
EXTERN_SYMS += cdra_read_thread pcsxr_native_thread
ifeq ($(BB_DISC_TIMING),1)
EXTERN_SYMS += cdt_enabled cdt_reader cdt_reads
endif

EXTERN_SYMS += chd_open_file chd_close chd_read chd_get_header rfopen rfclose

WRAP_SYMS := LoadMcd
EXTERN_SYMS += psx3d_idle_skip psx3d_idle_pointer psx3d_idle_delay
EXTERN_SYMS += psx3d_spu_worker_ticks psx3d_spu_worker_items psx3d_skip pica_display_changed

STEREO_WRAP_SYMS := psx3d_depth_cmd psx3d_stereo_set
WRAP_SYMS += $(STEREO_WRAP_SYMS)
EXTERN_SYMS += $(STEREO_WRAP_SYMS) $(addprefix __real_,$(STEREO_WRAP_SYMS)) psx3d_stereo_enabled psx3d_ztable psx3d_zframe gpu

UPLOAD_WRAP_SYMS := pica_settle_rect renderer_update_caches
WRAP_SYMS += $(UPLOAD_WRAP_SYMS)
EXTERN_SYMS += $(UPLOAD_WRAP_SYMS) pica_drawn_blocks pica_drawn_tiles pica_rtt_detected
EXTERN_SYMS += pica_init pica_exit pica_game_begin pica_game_end pica_flush_vertices pica_frame_started pica_frame_ended \
	pica_texmask pica_texmemo psx3d_skipgate pica_thread_call pica_thread_sync pica_state_lost pica_prepare_present pica_picture pica_stats pica_probe pica_debug pica_vertices pica_submit pica_prims pica_pmu pica_open_frame pica_async pica_double_buffer pica_wait_frame pica_frame_pending pica_dump_vram

source-epoch-check:
	+python3 tools/build/source-epoch.py

CORE_SYMS_STAMP := core/.breadbox-core-syms
core: source-epoch-check
	@printf '%s\n' "$(EXTERN_SYMS) | $(WRAP_SYMS)" | cmp -s - $(CORE_SYMS_STAMP) || { \
		rm -f core/pcsx_rearmed_libretro_ctr.a core/pcsx_rearmed_libretro_ctr.o core/pcsx_rearmed_libretro_ctr1.o; \
		rm -f core/libpcsxcore/cdriso.o core/libpcsxcore/cdrom-async.o \
			build/3ds/$(APP_BUILD)/emu.o build/3ds/$(APP_BUILD)/disc_timing.o build/3ds/$(APP_BUILD)/devnet.o; \
		printf '%s\n' "$(EXTERN_SYMS) | $(WRAP_SYMS)" > $(CORE_SYMS_STAMP); }
	$(MAKE) -C core -f Makefile.libretro platform=ctr CTR_GPU=pica EXTRA_EXTERN_SYMS="$(EXTERN_SYMS)" EXTRA_WRAP_SYMS="$(WRAP_SYMS)"

CORE_SYSTEMS := $(patsubst systems/%/core.mk,%,$(wildcard $(SYSTEMS:%=systems/%/core.mk)))
ifneq ($(CORE_SYSTEMS),)
.PHONY: system-cores
system-cores: core
	+python3 tools/build/core-blob.py $(CORE_SYSTEMS)
	python3 tools/build/ps1-arena.py
	python3 tools/build/system-linker.py $(SYSTEMS)
app: system-cores
endif

app: changelog-header title-version-check core
	@python3 tools/presets/check.py
	$(MAKE) -C build/3ds

.PHONY: changelog-header
changelog-header:
	python3 tools/build/changelog.py CHANGELOG.md $(APP_VERSION_HEADER) build/3ds/generated/whatsnew_text.h

MAKEROM    ?= makerom
BANNERTOOL ?= bannertool

VERSION ?= $(shell python3 tools/build/title-version.py encode $(APP_VERSION_HEADER))

title-version-check:
	@python3 tools/build/title-version.py header --check
	@python3 tools/build/title-version.py check $(APP_VERSION_HEADER) '$(VERSION)'

cia: app
	@python3 tools/build/update-release-check.py build/3ds/$(APP_OUTPUT).elf --private $(if $(UPDATE_DEVELOPMENT_PACKAGE),--development-package)
	$(BANNERTOOL) makebanner -i $(APP_META)/banner.png -a $(APP_META)/banner.wav -o build/3ds/$(APP_BUILD)/banner.bnr
	$(BANNERTOOL) makesmdh -s "$(APP_OUTPUT)" -l "$(APP_DESCRIPTION)" -p "BreadChaser" \
		-i $(APP_META)/icon.png -o build/3ds/$(APP_BUILD)/icon.icn
	python3 tools/art/smdh24.py build/3ds/$(APP_BUILD)/icon.icn $(APP_META)/icon24.png
	$(MAKEROM) -f cia -o build/3ds/$(APP_OUTPUT).cia -elf build/3ds/$(APP_OUTPUT).elf -rsf $(APP_META)/app.rsf \
		-icon build/3ds/$(APP_BUILD)/icon.icn -banner build/3ds/$(APP_BUILD)/banner.bnr -target t -ver $(VERSION)
	@python3 tools/build/title-version.py verify-cia build/3ds/$(APP_OUTPUT).cia '$(VERSION)' --title-id '$(APP_TITLE_ID)'

cxi: cia
	$(MAKEROM) -f cxi -o build/3ds/$(APP_OUTPUT).cxi -elf build/3ds/$(APP_OUTPUT).elf -rsf $(APP_META)/app.rsf \
		-icon build/3ds/$(APP_BUILD)/icon.icn -banner build/3ds/$(APP_BUILD)/banner.bnr -target t -ver $(VERSION)

clean:
	$(MAKE) -C core -f Makefile.libretro platform=ctr CTR_GPU=pica EXTRA_EXTERN_SYMS="$(EXTERN_SYMS)" clean
	$(MAKE) -C build/3ds clean
	rm -f $(CORE_SYMS_STAMP)
	rm -rf build/systems
	rm -f build/3ds/core-first-breadbox.ld build/3ds/$(APP_OUTPUT).cia build/3ds/$(APP_OUTPUT).cxi build/3ds/$(APP_OUTPUT).map build/3ds/$(APP_OUTPUT).smdh

.PHONY: breadbox
breadbox: cia

.PHONY: cia-development release
cia-development:
	$(MAKE) cia UPDATE_DEVELOPMENT_PACKAGE=1
release: cia
	@python3 tools/build/update-release-check.py build/3ds/$(APP_OUTPUT).elf
