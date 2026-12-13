#!/usr/bin/env xonsh

# Copyright (c) 2026 MicroHobby
# SPDX-License-Identifier: MIT

# The wasm machine has no u-boot and no environment device: fw_printenv and
# fw_setenv (aktualizr, greenboot, mars and ostree-u-boot.service call
# them) keep the environment in /boot/kw-uboot.env of the OSTree sysroot,
# where the initramfs reads it (kw-ostree.sh). Installed in place of
# libubootenv's, if a package brought them.

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True
$XONSH_SHOW_TRACEBACK = True

import os
import os.path
from torizon_templates_utils.colors import print,BgColor,Color

_MACHINE = os.environ.get('MACHINE')
_BUILD_PATH = os.environ.get('BUILD_PATH')
_IMAGE_MNT_ROOT = f"{_BUILD_PATH}/tmp/{_MACHINE}/mnt/root"

# get the actual script path, not the process.cwd
_path = os.path.dirname(os.path.abspath(__file__))

print("installing fw_printenv and fw_setenv for the wasm machine ...", color=Color.WHITE, bg_color=BgColor.GREEN)

for _t in ["fw_printenv", "fw_setenv"]:
    sudo -k install -D -m 755 @(f"{_path}/{_t}") @(f"{_IMAGE_MNT_ROOT}/usr/bin/{_t}")

print("fw_printenv and fw_setenv installed", color=Color.WHITE, bg_color=BgColor.GREEN)
