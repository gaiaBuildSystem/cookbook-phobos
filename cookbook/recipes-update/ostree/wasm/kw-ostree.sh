# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (c) 2026 MicroHobby
#
# /kw/lib/root.d/ostree.sh in the wasm machine's initramfs (cookbook-wasm's
# initramfs-busybox, whose /kw/lib/boot.sh sources it in every step):
# boots an OSTree sysroot image as u-boot's boot.src and
# ostree-prepare-root do on a device. Run by busybox sh, sourced: defines
# functions only.
#
# The distro image (LABEL=kwroot, erofs) is the OTA sysroot, as on a
# device's otaroot partition: ostree/repo, ostree/deploy/STATEROOT/deploy/
# HASH.SERIAL, boot/loader/uEnv.txt. The sysroot is an overlay of it with
# the upper layer on the data disk (or a tmpfs: 40-kw-overlay.sh), at
# /kw/sysroot, so whatever ostree writes (a deploy by aktualizr or mars, a
# new uEnv.txt, the u-boot environment below) is kept in the browser with
# the rest of the data disk. Then:
#
#   /mnt/root            the deployment, bound (writable: its /etc; /var,
#                        /home and the others are links into /sysroot)
#   /mnt/root/usr        the deployment's /usr bound read-only, as
#                        ostree-prepare-root does, with unkernel's kw layer
#                        (its /usr: kwbox, /usr/lib/kw, kw-overlay) copied
#                        in each boot. Not an overlay on top: ostree admin
#                        unlock (mars dev) mounts its own overlay on /usr,
#                        over the deployment's /usr, which the kernel allows
#                        only one overlay above the sysroot's (2 stacked at
#                        most), and the kw tools stay in it
#   /mnt/root/etc        the kw layer's /etc files copied in: kw-* ones
#                        each boot, the others only where missing
#   /mnt/root/sysroot    the sysroot (preswitch, from 90-root.sh), with
#                        ostree/deploy/STATEROOT/backing on a file system an
#                        overlay can take as its upper layer (ostree admin
#                        unlock keeps the unlocked /usr's changes there, and
#                        the sysroot is an overlay itself): the data disk's
#                        /data/distros/NAME/ostree-backing (ext4), else a
#                        directory in /run (tmpfs); emptied each boot, as
#                        ostree wants that data gone after a reboot
#   /run/ostree-booted   libostree, aktualizr and mars then find the
#                        booted deployment: the one whose device and inode
#                        are those of /
#
# Which deployment, as boot.src: OSTree's own uEnv.txt (written by every
# ostree admin deploy, sysroot.bootloader=uboot) names it in bootargs
# (ostree=/ostree/boot.N/STATEROOT/BOOTCSUM/0) and the previous one in
# bootargs2. The u-boot environment is /boot/kw-uboot.env in the sysroot,
# key=value lines, which the machine's fw_printenv and fw_setenv (the
# ostree recipe's wasm/) read and write: bootcount goes up each boot,
# userspace sets it back to 0 (ostree-u-boot.service, greenboot, aktualizr);
# above bootlimit (3) the boot takes bootargs2 and sets rollback=1; with
# rollback=1 and upgrade_available=1, upgrade_available and bootcount go to
# 0 (the rollback is kept). The kernel and initramfs in uEnv.txt are not
# used: the host loads the wasm kernel and this initramfs.

# ostree_sysroot DIR: whether DIR is an OSTree sysroot
ostree_sysroot() {
	[ -d "$1/ostree/deploy" ] && [ -e "$1/boot/loader" ]
}

# the u-boot environment: ostree_getenv KEY, ostree_setenv KEY VALUE
ostree_env=/kw/sysroot/boot/kw-uboot.env
ostree_getenv() {
	sed -n "s/^$1=//p" "$ostree_env" 2>/dev/null | tail -n 1
}
ostree_setenv() {
	local t=$ostree_env.new
	{ grep -v "^$1=" "$ostree_env" 2>/dev/null; printf '%s=%s\n' "$1" "$2"; } > "$t" && mv "$t" "$ostree_env"
}

# ostree_deployment: the deployment to boot, in $deploy (and why not, on
# the console, when there is none)
ostree_deployment() {
	local s=/kw/sysroot uenv=/kw/sysroot/boot/loader/uEnv.txt which=bootargs args a link bc
	deploy=
	[ -r "$uenv" ] || { echo "[initramfs] ostree: no boot/loader/uEnv.txt in the sysroot"; return 1; }

	# boot.src: bootlimit 3, bootcount + 1
	ostree_setenv bootlimit 3
	bc=$(ostree_getenv bootcount)
	case $bc in '' | *[!0-9]*) bc=1 ;; esac
	bc=$((bc + 1))
	if [ "$(ostree_getenv rollback)" = 1 ] && [ "$(ostree_getenv upgrade_available)" = 1 ]; then
		ostree_setenv upgrade_available 0
		bc=0
	fi
	if [ "$bc" -gt 3 ]; then
		bc=0
		if grep -q '^bootargs2=' "$uenv"; then
			which=bootargs2
			ostree_setenv rollback 1
			say "ostree: the last boots did not complete: rolling back to the previous deployment"
		fi
	fi
	ostree_setenv bootcount "$bc"
	syncdata

	args=$(sed -n "s/^$which=//p" "$uenv" | tail -n 1)
	for a in $args; do
		case $a in ostree=*) link=${a#ostree=} ;; esac
	done
	[ -n "$link" ] || { echo "[initramfs] ostree: no ostree= in $which of uEnv.txt"; return 1; }
	deploy=$(readlink -f "$s$link")
	case $deploy in
	"$s"/ostree/deploy/*/deploy/*) ;;
	*) echo "[initramfs] ostree: $link is not a deployment"; deploy=; return 1 ;;
	esac
	[ -d "$deploy/usr" ] || { echo "[initramfs] ostree: $deploy has no /usr"; deploy=; return 1; }
	a=
	[ "$which" = bootargs ] || a=" (rollback: bootargs2)"
	echo "[initramfs] ostree: ${deploy#$s}$a"
}

# ostree_etc DIR: the kw layer's /etc files in DIR, the deployment's /etc
ostree_etc() {
	local f
	(cd /kw/lower/layer/etc 2>/dev/null && find . -type f) | while IFS= read -r f; do
		f=${f#./}
		case $f in */*) mkdir -p "$1/${f%/*}" ;; esac
		case ${f##*/} in
		kw-*) cp -a "/kw/lower/layer/etc/$f" "$1/$f" ;;
		*) [ -e "$1/$f" ] || cp -a "/kw/lower/layer/etc/$f" "$1/$f" ;;
		esac
	done
}

# ostree_usr DIR: the kw layer's /usr files in DIR, the deployment's /usr
# (the files and links, replaced, so none is written through a hard link
# into the repo; unkernel names them kw-* or puts them under /usr/lib/kw,
# so none is the distro's)
ostree_usr() {
	local f
	(cd /kw/lower/layer/usr 2>/dev/null && find . ! -type d) | while IFS= read -r f; do
		f=${f#./}
		case $f in */*) mkdir -p "$1/${f%/*}" ;; esac
		rm -f "$1/$f"
		cp -a "/kw/lower/layer/usr/$f" "$1/$f"
	done
}

# ostree_backing UPPER: ostree/deploy/STATEROOT/backing of the deployment
# on a real file system (see the top), empty; UPPER is the sysroot's upper
# layer, on the data disk or not
ostree_backing() {
	local src stateroot=${deploy#/kw/sysroot/ostree/deploy/}
	stateroot=${stateroot%%/*}
	ostree_backing=/kw/sysroot/ostree/deploy/$stateroot/backing
	case $1 in
	/data/*) src=${1%/*}/ostree-backing ;;
	*) src=/run/kw-ostree-backing ;;
	esac
	rm -rf "$src" && mkdir -p "$src" "$ostree_backing" &&
		mount --bind "$src" "$ostree_backing"
}

# overlay LOWER UPPER WORK: for a sysroot image, the deployment as the root
# (see the top); any other image as before
overlay() {
	ostree_sysroot "$1" || { overlay_plain "$@"; return; }
	mkdir -p /kw/sysroot
	mount -t overlay overlay -o "lowerdir=$1,upperdir=$2,workdir=$3,redirect_dir=off,index=off,xino=off,metacopy=off" /kw/sysroot || return 1
	if ! ostree_deployment || ! ostree_backing "$2"; then
		unroot
		return 1
	fi
	ostree_usr "$deploy/usr"
	ostree_etc "$deploy/etc"
	if ! mount --bind "$deploy" /mnt/root ||
		! mount --bind "$deploy/usr" /mnt/root/usr ||
		! mount -o remount,bind,ro /mnt/root/usr; then
		unroot
		return 1
	fi
}

unroot() {
	! mountpoint -q /mnt/root/usr || umount /mnt/root/usr
	! mountpoint -q /mnt/root || umount /mnt/root
	[ -z "$ostree_backing" ] || ! mountpoint -q "$ostree_backing" || umount "$ostree_backing"
	! mountpoint -q /kw/sysroot || umount /kw/sysroot
}

# preswitch: the sysroot at /sysroot, and the flag that the root is an
# OSTree deployment (an empty /run/ostree-booted: libostree reads it as an
# empty dictionary and finds the deployment by the device and inode of /)
preswitch() {
	mountpoint -q /kw/sysroot || return 0
	mkdir -p /mnt/root/sysroot
	mount --move /kw/sysroot /mnt/root/sysroot || return 1
	: > /mnt/root/run/ostree-booted
}
