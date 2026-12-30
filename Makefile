# This Makefile is only necessary to build a optimized release build.
# The plugin will work when put in the addons dir without being "built".

BUILD_ROOT_DIR := build
BUILD_DIR_STRUCTURE := addons/GodotTogether
BUILD_FILES_DIR := $(BUILD_ROOT_DIR)/$(BUILD_DIR_STRUCTURE)
ZIP_PATH := $(BUILD_ROOT_DIR)/GodotTogether.zip

ESSENTIAL_ROOT_PATHS := src plugin.cfg .gitignore install_instructions.txt LICENSE

CMD_HANDLER_SCRIPT := addons/GodotTogether/src/scripts/cmdline.gd
CMD_FLAGS := --path "$(realpath ../../)" --editor --headless --no-header --script $(CMD_HANDLER_SCRIPT)

.PHONY: release release-check build-dir pack test clean

release: release-check pack
	#cd $(BUILD_ROOT_DIR) && zip -r ../$(ZIP_PATH) $(BUILD_DIR_STRUCTURE)
	
	@echo ""
	@echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
	@echo " Make sure create a .gdsig signature if you're publishing this!"
	@echo " Otherwise auto update will NOT work!"
	@echo ""
	@echo "Also make sure the plugin version is valid and not 'unreleased'."
	@echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
	@echo ""

release-check:
	godot $(CMD_FLAGS) --gdt-run-tests --gdt-test-env --gdt-no-update-check --gdt-release-check

build-dir: clean
	mkdir -p $(BUILD_FILES_DIR)
	touch $(BUILD_ROOT_DIR)/.gdignore
	
	cp -r $(ESSENTIAL_ROOT_PATHS) $(BUILD_FILES_DIR)

pack: build-dir
	cd $(BUILD_ROOT_DIR) && zip -r ../$(ZIP_PATH) $(BUILD_DIR_STRUCTURE)

test:
	godot $(CMD_FLAGS) --gdt-run-tests --gdt-test-env --gdt-no-update-check

clean:
	rm -rf $(BUILD_ROOT_DIR)
