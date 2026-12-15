#!/usr/bin/env xonsh

# Copyright (c) 2026 MicroHobby
# SPDX-License-Identifier: MIT

# The wasm machine has no u-boot and no environment device: fw_printenv and
# fw_setenv (aktualizr, greenboot, mars and ostree-u-boot.service call
# them) keep the environment in /boot/kw-uboot.env of the OSTree sysroot,
# where the initramfs reads it (kw-ostree.sh). Installed in place of
# libubootenv's, if a package brought them.
#
# And unkernel's kw layer (the kw tools and runtime: kwbox, /usr/lib/kw,
# kw-overlay, guest Vulkan's and VA-API's drivers, the kw-* /etc files) in
# the rootfs, so in the OSTree commit with the kernel it belongs to: on
# DeimOS the initramfs puts it on top of the root as an overlay layer, on
# an OSTree deployment it is part of the read-only /usr and of /etc. From
# unkernel's base, which the unkernel-guest recipe builds (its build step
# runs before this one). The /usr files replace the rootfs's; in /etc the
# kw-* files do, the others only where the rootfs has none. And /data.

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True
$XONSH_SHOW_TRACEBACK = True

import os
import os.path
from torizon_templates_utils.colors import print,BgColor,Color
from torizon_templates_utils.errors import Error_Out,Error

_MACHINE = os.environ.get('MACHINE')
_BUILD_PATH = os.environ.get('BUILD_PATH')
_IMAGE_MNT_ROOT = f"{_BUILD_PATH}/tmp/{_MACHINE}/mnt/root"

# get the actual script path, not the process.cwd
_path = os.path.dirname(os.path.abspath(__file__))

print("installing fw_printenv and fw_setenv for the wasm machine ...", color=Color.WHITE, bg_color=BgColor.GREEN)

for _t in ["fw_printenv", "fw_setenv"]:
    sudo -k install -D -m 755 @(f"{_path}/{_t}") @(f"{_IMAGE_MNT_ROOT}/usr/bin/{_t}")

print("fw_printenv and fw_setenv installed", color=Color.WHITE, bg_color=BgColor.GREEN)

print("installing unkernel's kw layer in the rootfs ...", color=Color.WHITE, bg_color=BgColor.GREEN)

_LAYER = f"{_BUILD_PATH}/tmp/{_MACHINE}/unkernel-build/initramfs/base-root/kw/layer"
if not os.path.isfile(f"{_LAYER}/usr/bin/kwbox"):
    Error_Out(f"{_LAYER} not found (the unkernel-guest recipe builds it)", Error.ENOENT)

sudo -k cp -a --no-preserve=ownership @(f"{_LAYER}/usr/.") @(f"{_IMAGE_MNT_ROOT}/usr/")
# /data, the data disk's mount point (the kw layer's /data on DeimOS): a
# deployment's top directory is immutable, the initramfs cannot make it
sudo -k install -d -m 755 @(f"{_IMAGE_MNT_ROOT}/data")

for _dir, _dirs, _names in os.walk(f"{_LAYER}/etc"):
    _rel = os.path.relpath(_dir, _LAYER)
    for _n in _names:
        _dst = f"{_IMAGE_MNT_ROOT}/{_rel}/{_n}"
        if _n.startswith("kw-") or not os.path.lexists(_dst):
            sudo -k install -d -m 755 @(os.path.dirname(_dst))
            sudo -k cp -a --no-preserve=ownership @(f"{_dir}/{_n}") @(_dst)

print("unkernel's kw layer installed", color=Color.WHITE, bg_color=BgColor.GREEN)
