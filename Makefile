.PHONY: default clean distclean local check cleanvars uefi-cd-test legacy-cd-test uefi-usb-test legacy-usb-test secure-usb-test install-usb-test legacy-installed-test uefi-installed-test

ISO := live-image-amd64.hybrid.iso
MEM := 4G
CONFIG_TREE := $(shell find config/)

.DELETE_ON_ERROR:

default: $(ISO).sha256

$(ISO).sha256: $(ISO)
	sha256sum $(ISO) > $(ISO).sha256

$(ISO): $(CONFIG_TREE) auto/config | check
	lb config --iso-volume "towel-$$(date +%Y%m%d)"
	lb clean noauto
	lb build

ifeq ($(wildcard local/live-build/),)
local:
	mkdir -p local
	git -C local clone https://salsa.debian.org/live-team/live-build.git
else
local:
	git -C local/live-build/ pull
endif

clean:
	lb clean
	rm -rf tmp/*

distclean:
	lb clean --purge
	rm -rf tmp/*

check:
	shellcheck auto/* config/hooks/live/* config/includes.chroot/usr/local/bin/*

tmp/:
	mkdir -p tmp/

# A variety of tests:
QEMU_COMMON := -enable-kvm -m $(MEM) -machine q35
QEMU_SECURE := -enable-kvm -m $(MEM) -machine q35,smm=on
OVMF_DIR := /usr/share/OVMF
VARS_UEFI := tmp/vm_vars.fd
VARS_UEFI_SECURE := tmp/vm_vars.ms.fd
FW_UEFI := -drive if=pflash,format=raw,readonly=on,file=$(OVMF_DIR)/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=$(VARS_UEFI)
FW_UEFI_SECURE := -drive if=pflash,format=raw,readonly=on,file=$(OVMF_DIR)/OVMF_CODE_4M.ms.fd -drive if=pflash,format=raw,file=$(VARS_UEFI_SECURE)
TARGET_STICK := tmp/target-usb.img
STICK_OPTS := -drive if=none,id=usbstick,format=raw,file=$(TARGET_STICK) -device usb-storage,bus=xhci.0,drive=usbstick,removable=on

cleanvars:
	rm -rf $(VARS_UEFI) $(VARS_UEFI_SECURE)

$(TARGET_STICK): | tmp/
	qemu-img create -f raw $(TARGET_STICK) 4G

$(VARS_UEFI): | tmp/
	cp $(OVMF_DIR)/OVMF_VARS_4M.fd $(VARS_UEFI)

$(VARS_UEFI_SECURE): | tmp/
	cp $(OVMF_DIR)/OVMF_VARS_4M.ms.fd $(VARS_UEFI_SECURE)

legacy-cd-test:
	qemu-system-x86_64 $(QEMU_COMMON) -cdrom $(ISO)

uefi-cd-test: $(VARS_UEFI)
	qemu-system-x86_64 $(QEMU_COMMON) $(FW_UEFI) -cdrom $(ISO)

legacy-usb-test:
	qemu-system-x86_64 $(QEMU_COMMON) -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on

uefi-usb-test: $(VARS_UEFI)
	qemu-system-x86_64 $(QEMU_COMMON) $(FW_UEFI) -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on

secure-usb-test: $(VARS_UEFI_SECURE)
	qemu-system-x86_64 $(QEMU_SECURE) -global driver=cfi.pflash01,property=secure,value=on $(FW_UEFI_SECURE) -device qemu-xhci,id=xhci -drive if=none,id=usbstick,format=raw,readonly=on,file=$(ISO) -device usb-storage,bus=xhci.0,drive=usbstick,removable=on

install-usb-test: $(TARGET_STICK) $(VARS_UEFI)
	qemu-system-x86_64 $(QEMU_COMMON) $(FW_UEFI) -device qemu-xhci,id=xhci -drive if=none,id=liveiso,format=raw,readonly=on,file=$(ISO) -device usb-storage,bus=xhci.0,drive=liveiso,removable=on,bootindex=1 $(STICK_OPTS),bootindex=2

legacy-installed-test: $(TARGET_STICK)
	qemu-system-x86_64 $(QEMU_COMMON) -device qemu-xhci,id=xhci $(STICK_OPTS)

uefi-installed-test: $(TARGET_STICK) $(VARS_UEFI)
	qemu-system-x86_64 $(QEMU_COMMON) $(FW_UEFI) -device qemu-xhci,id=xhci $(STICK_OPTS)

secure-installed-test: $(TARGET_STICK) $(VARS_UEFI_SECURE)
	qemu-system-x86_64 $(QEMU_SECURE) -global driver=cfi.pflash01,property=secure,value=on $(FW_UEFI_SECURE) -device qemu-xhci,id=xhci $(STICK_OPTS)
