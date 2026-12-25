# Towel Live

## Summary
A Debian (Sid) based live system builder. It is intended to run on a Debian amd64 system, possibly virtual.

## Build Prerequisites
The only thing absolutely required is live-build, but to follow the recommended build process, the following are required:
* make
* git
* shellcheck
* qemu-system-x86, qemu-utils, ovmf and seabios (for testing)
* KVM access (also for testing)

If your computer does not support KVM, remove the `-enable-kvm` switch from the QEMU_COMMON and QEMU_SECURE variables in `Makefile`.

## Recommended steps to create an ISO
```
git clone https://github.com/juergen66/towel.git
cd towel
make local
sudo make
```

A word about the `make local` step: This clones the official live-build repository into the `local/` directory in the source tree. `lb` looks for scripts to run in this directory with higher priority than the scripts that come with the live-build package. In that way, you can run the latest scripts without having to install from the repository system wide.

## Usage
The image can still be written to a DVD using your favorite burner software, but a more common approach will be to write it to a USB device, most likely a thumb drive.

### dd et al.
You can just `dd` the image to your thumb drive in the canonical way:
```
sudo dd if=live-image-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress oflag=sync
```
where /dev/sdX is the drive you want to use.

**STANDARD DISCLAIMER: This will utterly destroy anything you previously had on the drive**

This leaves you with a drive that essentially emulates an optical boot medium. Most notably, it is read only. It only uses about the first 1.5GB of the drive. The rest could be converted to storage space, but some operating systems have a hard time accessing that. See the next paragraph for a solution to that conundrum.

### live-usb
The live system comes with `live-usb`, a utility to install it on a drive in a way that leaves the leftover storage space easily accessible: It (optionally) creates one big partition on the drive, copies the live system to that partition, and makes it bootable.

`live-usb` will only run from a towel live system. The most common approach is to copy the image to a thumb drive as described above, boot it to RAM, and then use live-usb for the 'real' installation.

See `live-usb -h` for a complete list of options. For example, you can mount a downloaded ISO, and write the system using the mount point as the source (`-s /mnt/`).

`live-usb` will mirror some directories, depending on the options it is run with, from the source to the destination drive. These directories will be completely overwritten - **all previous contents are going to be removed**.

Run without `-g`, `-f` or `-p`, `live-usb <destination>` will only mirror the `/live/` directory. If any of `-g`, `-f` or `-p` are given, it will also mirror `/boot/` and `/EFI/` (if present). No other directories will be mirrored.

If `live-usb` is interrupted, the destination drive is likely to be unbootable. Re-run it with  the same options to fix that.

The two most common use cases are:
#### Install from scratch
`live-usb -p /dev/sdX` will partition the drive, copy the currently running system to it, and make it bootable.

**This, too, will completely destroy everything that was on the drive. Make sure to specify the correct device!** `live-usb` will give you a quick summary of what it is about to do, and ask for confirmation.

#### Update an existing system
`live-usb -g /dev/sdX` will only update the live system by mirroring `/live/`, `/boot/` and `/EFI/` from the running system (under `/run/live/medium`) to the root of the first partition of the target drive, and reinstall GRUB. Everything besides `/live/`, `/boot/` and `/EFI/` on the destination will remain untouched.

Please note that, while you can run `live-usb` without `-g`, it is not recommended: The GRUB menu will not be updated, so if the new source comes with an updated kernel, the menu entries will point to non-existent kernels.

## Runtime Customization
### include/ Directory
If a directory named `include` is found in the root of the boot medium, its contents are copied into the root of the running system.

**Note**:

This copy (actually rsync) runs relatively early during the boot process. Still, there is no guarantee that configuration files copied here will be available by the time the service they modify starts. If you want to make sure, restart/reload the service later in AUTOEXEC.BAT.

Ownership and permissions will not be copied in any useful way in this process. If files copied need specific ownership and mode, set those in AUTOEXEC.BAT later.

The copy has a sixty second time limit. Besides, files copied like this end up in RAM. The feature is intended to copy a few scripts or configuration files; keep it light. Should the copy run into the timeout, it may leave behind a partial copy of `include`.

The `include` directory is copied by a service called `early-towel`. If it does not seem to work, try looking at that service's status: `systemctl status early-towel.service`.

`AUTOEXEC.BAT` (below) gets its line endings converted to UNIX conventions before running. The same is *not* done for the files in `include/`. If you need them to have UNIX line endings, you can run `fromdos` against them in `AUTOEXEC.BAT` (or just create them in Linux).

### AUTOEXEC.BAT
A valid Bash script in the root of the boot medium and named `AUTOEXEC.BAT` (case insensitive - `AuToExEc.BaT` will work) is executed late during the boot process.

**Note**:

This script also has a sixty second time limit. It holds up the automatic login to the live system, so if you need to kick off something long running, run it in the background. If the script runs into the timeout, everything that has been started by it will be killed, including background processes.

Also note that while `AUTOEXEC.BAT` is guaranteed to run after the network system has been initialized, there is no guarantee that the network is actually connected.

One possible use is to store an archive in the `include` directory (see above), and unpack it using `AUTOEXEC.BAT`.

The working directory of `AUTOEXEC.BAT` is the root of the live system. It gets copied from its initial location on the boot medium to /AUTOEXEC.BAT (always uppercase), and processed with `fromdos`. The latter is in case it was edited under Windows; Windows line endings will cause the script to fail in bash.

`AUTOEXEC.BAT` is run by a service called `late-towel`. If it does not seem to work, try looking at that service's status: `systemctl status late-towel.service`. Also note that everything started from `late-towel` is tied to the life cycle of the service, so background jobs started from there will be killed when the service gets killed or restarted. If `AUTOEXEC.BAT` fails, the service will be marked as failed, too.

### /root/.xinitrc.d
Any files in `/root/.xinitrc.d` in the live system are processed while the X11 system starts. This can be used to run scripts specific to the GUI environment. These scripts will typically be deposited there from the `include` directory and/or by `AUTOEXEC.BAT`.

**Note:**
These scripts follow the run-parts standard. That means their names can only use alphanumeric characters, underscores ('_') and dashes ('-'). Thus, `.sh` extensions (for example) will cause scripts to be ignored. The scripts must have the execute bit set. If the scripts came from the `include/` directory, this is not guaranteed. The best solution is to set the execute bit from `AUTOEXEC.BAT` (`chmod u+x /root/.xinitrc.d/*`).

The scripts run in lexicographical order, and stay in the foreground. Thus, a script that does not terminate will hold up all the ones that come after it and with them the entire start process of X11.

## License
The contents of this repository are covered by the MIT license.
Note, however, that any live images created using these scripts are still subject to the licenses of the component packages.
