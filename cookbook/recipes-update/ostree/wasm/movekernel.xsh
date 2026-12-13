#!/usr/bin/env xonsh

# Copyright (c) 2026 MicroHobby
# SPDX-License-Identifier: MIT

# movekernel.py for the wasm machine: ostree admin deploy needs a kernel in
# the commit, /usr/lib/modules/KVER/vmlinuz, and the wasm machine's is no
# file in /boot. The commit carries the wasm kernel the page boots
# (deploy/vmlinux32.wasm, the linux-wasm recipe's) under that name, KVER
# its release (linux-build/up/include/config/kernel.release), and
# moveinitramfs.py adds the initramfs next to it. The host loads the kernel
# and the initramfs from its own files; these are in the deployments (and
# /boot/ostree) for a later OTA update of them.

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
_KERNEL = f"{_BUILD_PATH}/tmp/{_MACHINE}/deploy/vmlinux32.wasm"
_RELEASE = f"{_BUILD_PATH}/tmp/{_MACHINE}/linux-build/up/include/config/kernel.release"

for _f in [_KERNEL, _RELEASE]:
    if not os.path.isfile(_f):
        Error_Out(f"{_f} not found (the linux-wasm recipe builds and deploys the kernel)", Error.ENOENT)

with open(_RELEASE) as f:
    _kver = f.read().strip()

# the commit has one kernel: other module directories (a reused image) go
_modules = f"{_IMAGE_MNT_ROOT}/usr/lib/modules"
sudo -k mkdir -p @(_modules)
for _d in os.listdir(_modules):
    if _d != _kver:
        sudo -k rm -rf @(f"{_modules}/{_d}")

print(f"the wasm kernel in /usr/lib/modules/{_kver}/vmlinuz ...", color=Color.WHITE, bg_color=BgColor.GREEN)
sudo -k install -D -m 644 @(_KERNEL) @(f"{_modules}/{_kver}/vmlinuz")
print("wasm kernel moved", color=Color.WHITE, bg_color=BgColor.GREEN)
