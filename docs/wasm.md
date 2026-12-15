# PhobOS in a browser: the `wasm` machine

`distro-phobos-wasm.json` builds PhobOS for unkernel: Linux compiled to
WebAssembly, which runs the arm64 user space in a browser or Node. It
needs the `cookbook-wasm` checkout next to this one (it is the second
search path) and builds as any other machine:

```bash
./gaia/scripts/bitcook/gaia.ts --buildPath /home/<user>/workdir --distro ./cookbook-phobos/distro-phobos-wasm.json --installHostDeps
```

`deploy/web-assets/` is then a web page that boots it (`node
deploy/web-assets/serve.mjs`, see `cookbook-wasm`'s README). The machine
has no bootloader, no partitions and no kernel of its own in the image:
the host loads the kernel and cookbook-wasm's initramfs, and the image is
the OTA sysroot as a read-only erofs, its changes on the browser's data
disk. What the OSTree side does differently, all for the `wasm` machine
only (`*-wasm.json` next to the recipes' own):

- **The image is the OTA disk's root.** The OTA steps run as on the other
  machines (the commit, `-ota.img` from `createotadisk.py`, the push), and
  `ostree-wasm.json` sets `UNKERNEL_EROFS_SOURCE=ota`: cookbook-wasm's
  `erofs.xsh` packs the `-ota.img`'s root partition (the OSTree sysroot:
  the repo, the deployment and `boot/loader/uEnv.txt`), which
  `createotadisk.py` leaves mounted at `tmp/wasm/mnt/root-ota`, as the
  erofs image the page boots (adding `usr/lib/kw-distro` and `kw-image`
  at its top, which the initramfs reads). The distro lists `cookbook`
  before `../cookbook-wasm/cookbook`, so the OTA image exists when
  `erofs.xsh` runs.
- **unkernel's kw layer in the commit.** On DeimOS the initramfs puts
  unkernel's kw layer (kwbox, `/usr/lib/kw`, kw-overlay, the guest Vulkan
  and VA-API drivers, the kw-* `/etc` files) on top of the root as an
  overlay layer; an OSTree `/usr` takes no extra overlay (`mars dev`
  mounts its own), so `wasm/deploy.xsh` installs the layer in the rootfs
  before the commit, and updates carry it with the kernel it belongs to.
  It also makes `/data`, the data disk's mount point: ostree makes a
  deployment's top directory immutable, so the initramfs cannot (for a
  deployment without one it clears the flag for the `mkdir`).
- **The kernel in the commit.** `ostree admin deploy` needs one in
  `/usr/lib/modules/KVER/`: `wasm/movekernel.xsh` puts the wasm kernel
  there (`vmlinux32.wasm`, which the page boots), and `moveinitramfs.py`
  the initramfs, as on the other machines.
- **The boot.** The distro leaves out `ostree-initramfs`; the initramfs
  is cookbook-wasm's, and `wasm/initramfs.xsh` adds `wasm/kw-ostree.sh` to
  it (`/kw/lib/root.d/ostree.sh`). It does what u-boot's `boot.src` and
  `ostree-prepare-root` do: the sysroot is an overlay of the image with
  its changes on the data disk, `/boot/loader/uEnv.txt` (which every
  `ostree admin deploy` writes, by aktualizr, mars or by hand) names the
  deployment in `bootargs` (`bootargs2` for a rollback), the deployment
  becomes `/` with `/sysroot` under it and a read-only `/usr`, and `/run/ostree-booted` lets libostree, aktualizr
  and mars find the booted deployment. `ostree admin unlock` (`mars dev`)
  works: the sysroot is an overlay, which an overlay cannot take as its
  upper layer, so `ostree/deploy/phobos/backing`, where unlock keeps the
  unlocked `/usr`'s changes, is the data disk's
  `/data/distros/phobos/ostree-backing` (or memory without a data disk),
  emptied each boot as ostree expects.
- **The u-boot environment.** There is none, so `wasm/fw_printenv` and
  `wasm/fw_setenv` keep it as `key=value` lines in `/boot/kw-uboot.env` of
  the sysroot, saved with the data disk. The initramfs keeps `boot.src`'s
  rules on it: `bootcount` goes up each boot and userspace sets it back
  (`ostree-u-boot.service`, greenboot, aktualizr); above 3 the boot takes
  `bootargs2` and sets `rollback=1`. An update ends with a reboot, after
  which the page loads again and boots the new deployment.
- **Docker.** iptables stays legacy, as on the other machines (the wasm
  kernel has the legacy tables). `docker-wasm.json` adds what unkernel's
  kernel needs, as unkernel's own Debian image does: crun with unkernel's
  wrapper (`/usr/local/libexec/kw-docker-runtime`: no device cgroup, the
  kernel has no `bpf(2)`) as the default runtime, and in
  `/etc/docker/daemon.json` the data root on the data disk
  (`/data/distros/phobos/docker`: overlay2 cannot keep its layers on the
  overlay root), Docker's own image store (the containerd snapshotter off),
  `ip6tables` off (no IPv6) and host cgroup namespaces.
- **Left out** with the bootloaders: the board recipes (`recipes-qcom`,
  `recipes-synaptics`), Gaia Core's kernel and firmware, `fstab` (the
  initramfs mounts the root) and `resize-helper`.

The page's "Clean storage" deletes the data disk, so also every deployment
an update made and the u-boot environment: the next boot is the image's
deployment again.
