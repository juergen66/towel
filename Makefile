.PHONY: default clean distclean local check uefi-cd-test legacy-cd-test uefi-usb-test legacy-usb-test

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

check:
	shellcheck auto/* config/hooks/live/* config/includes.chroot/usr/local/bin/*

uefi-cd-test:
	qemu-system-x86_64 -enable-kvm -m $(MEM) -cdrom $(ISO) -bios /usr/share/qemu/OVMF.fd

legacy-cd-test:
	qemu-system-x86_64 -enable-kvm -m $(MEM) -cdrom $(ISO) -bios /usr/share/seabios/bios-256k.bin

uefi-usb-test:
	qemu-system-x86_64 -enable-kvm -m $(MEM) -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on -bios /usr/share/qemu/OVMF.fd

legacy-usb-test:
	qemu-system-x86_64 -enable-kvm -m $(MEM) -drive readonly=on,if=none,id=usbstick,format=raw,file=$(ISO) -device qemu-xhci,id=xhci -device usb-storage,bus=xhci.0,drive=usbstick,removable=on -bios /usr/share/seabios/bios-256k.bin

secure-usb-test:
	mkdir -p tmp/
	cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd tmp/vm_vars.fd
	qemu-system-x86_64 -enable-kvm -machine q35,smm=on -global driver=cfi.pflash01,property=secure,value=on -m $(MEM) -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd -drive if=pflash,format=raw,file=tmp/vm_vars.fd -device qemu-xhci,id=xhci -drive if=none,id=usbstick,format=raw,readonly=on,file=$(ISO) -device usb-storage,bus=xhci.0,drive=usbstick,removable=on,bootindex=1

install-usb-test:
	mkdir -p tmp/
	qemu-img create -f raw tmp/target-usb.img 4G
	cp /usr/share/OVMF/OVMF_VARS_4M.fd tmp/vm_vars.fd
	qemu-system-x86_64 -enable-kvm -machine q35 -m $(MEM) -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=tmp/vm_vars.fd -device qemu-xhci,id=xhci -drive if=none,id=liveiso,format=raw,readonly=on,file=$(ISO) -device usb-storage,bus=xhci.0,drive=liveiso,removable=on,bootindex=1 -drive if=none,id=targetusb,format=raw,file=tmp/target-usb.img -device usb-storage,bus=xhci.0,drive=targetusb,removable=on,bootindex=2

run-installed-test:
	mkdir -p tmp/
	cp /usr/share/OVMF/OVMF_VARS_4M.fd tmp/vm_vars.fd
	qemu-system-x86_64 -enable-kvm -machine q35 -m $(MEM) -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd -drive if=pflash,format=raw,file=tmp/vm_vars.fd -device qemu-xhci,id=xhci -drive if=none,id=targetusb,format=raw,file=tmp/target-usb.img -device usb-storage,bus=xhci.0,drive=targetusb,removable=on,bootindex=1
