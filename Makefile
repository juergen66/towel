.PHONY: default clean distclean config check uefi-test legacy-test local clone

ISO := live-image-amd64.hybrid.iso
STAMP := config/common
CONFIG_TREE := $(shell find config/)

.DELETE_ON_ERROR:

default: $(ISO).sha256

$(ISO).sha256: $(ISO)
	sha256sum $(ISO) > $(ISO).sha256

$(ISO): $(STAMP) $(CONFIG_TREE) | check
	lb clean noauto
	lb build

$(STAMP): auto/config
	lb config

config: $(STAMP)

clean:
	lb clean

distclean:
	lb clean --purge

check:
	shellcheck auto/* config/hooks/live/* config/includes.chroot/root/bin/* config/includes.chroot/usr/local/bin/*

uefi-cd-test:
	qemu-system-x86_64 -enable-kvm -m 2048 -cdrom $(ISO) -bios /usr/share/qemu/OVMF.fd

legacy-cd-test:
	qemu-system-x86_64 -enable-kvm -m 2048 -cdrom $(ISO) -bios /usr/share/seabios/bios.bin

uefi-usb-test:
	qemu-system-x86_64 -enable-kvm -m 2048  -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on -bios /usr/share/qemu/OVMF.fd

legacy-usb-test:
	qemu-system-x86_64 -enable-kvm -m 2048  -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on -bios /usr/share/seabios/bios.bin

local:
	mkdir -p local
	git -C local clone https://salsa.debian.org/live-team/live-build.git

# This is literally just a reminder to myself how to clone the repository
clone:
	git clone git@github.com:juergen66/towel.git
