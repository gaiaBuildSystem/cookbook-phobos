#!/usr/bin/env xonsh

# Copyright (c) 2026 MicroHobby
# SPDX-License-Identifier: MIT

# The wasm machine's initramfs is cookbook-wasm's initramfs-busybox (not
# ostree-initramfs, which the distro excludes: its ostree-prepare-root
# wants ostree= on the kernel command line, which the host sets). Its
# /kw/lib/boot.sh sources /kw/lib/root.d/*.sh: this adds kw-ostree.sh
# there, which boots the deployment of the OSTree sysroot image as u-boot
# and ostree-prepare-root do. Runs after initramfs-busybox's kw.xsh (that
# recipe comes first).

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True
$XONSH_SHOW_TRACEBACK = True

import os
import os.path
from torizon_templates_utils.colors import print,BgColor,Color
from torizon_templates_utils.errors import Error_Out,Error

_INITRAMFS_PATH = os.environ.get('INITRAMFS_PATH')

# get the actual script path, not the process.cwd
_path = os.path.dirname(os.path.abspath(__file__))

if not os.path.isfile(f"{_INITRAMFS_PATH}/kw/lib/boot.sh"):
    Error_Out(f"{_INITRAMFS_PATH}/kw/lib/boot.sh not found (cookbook-wasm's initramfs-busybox makes it)", Error.ENOENT)

print("adding the OSTree boot to the initramfs ...", color=Color.WHITE, bg_color=BgColor.GREEN)
sudo -k install -D -m 644 -o 0 -g 0 @(f"{_path}/kw-ostree.sh") @(f"{_INITRAMFS_PATH}/kw/lib/root.d/ostree.sh")
print("OSTree boot added to the initramfs", color=Color.WHITE, bg_color=BgColor.GREEN)
