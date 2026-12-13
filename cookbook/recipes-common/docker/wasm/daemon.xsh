#!/usr/bin/env xonsh

# Copyright (c) 2026 MicroHobby
# SPDX-License-Identifier: MIT

# Docker on the wasm machine (unkernel's kernel), as unkernel's own Debian
# image runs it (its docker shim, guest/distro/debian): /etc/docker/
# daemon.json (merged into one that is already there) with
#
#   data-root            /data/distros/NAME/docker, on the data disk (ext4):
#                        overlay2 cannot keep its layers on the root, an
#                        overlay itself (with no data disk Docker falls
#                        back to vfs there); NAME is the distro's on the
#                        data disk (/usr/lib/kw-distro, unkernel-guest's
#                        erofs.xsh), so "Clean storage" on the page deletes
#                        the images too, and a kw-overlay discard keeps them
#   features             containerd-snapshotter off: images stay in Docker's
#                        own store under data-root (recent Docker CE keeps
#                        them in containerd's, /var/lib/containerd, on the
#                        root)
#   ip6tables            false: the kernel has no IPv6
#   default-cgroupns-mode  host: no cgroup namespaces
#   default-runtime      kw-crun, /usr/local/libexec/kw-docker-runtime from
#                        unkernel's checkout: crun (this recipe's
#                        targetDeps) with every device allowed (the device
#                        cgroup is a BPF program, and the kernel has no
#                        bpf(2)) and without Docker's empty blockIO (the
#                        kernel has no io controller)
#
# iptables stays as Gaia Core's docker recipe sets it (iptables-legacy): the
# wasm kernel has the legacy tables (cookbook-wasm's linux-wasm defconfig).

# use the xonsh environment to update the OS environment
$UPDATE_OS_ENVIRON = True
# always return if a cmd fails
$XONSH_SUBPROC_CMD_RAISE_ERROR = True
$XONSH_SHOW_TRACEBACK = True

import os
import re
import json
import shutil
import os.path
import subprocess
from torizon_templates_utils.colors import print,BgColor,Color
from torizon_templates_utils.errors import Error_Out,Error

_MACHINE = os.environ.get('MACHINE')
_BUILD_PATH = os.environ.get('BUILD_PATH')
_IMAGE_MNT_ROOT = f"{_BUILD_PATH}/tmp/{_MACHINE}/mnt/root"
_UNKERNEL_PATH = f"{_BUILD_PATH}/tmp/{_MACHINE}/unkernel"
_RUNTIME = "usr/local/libexec/kw-docker-runtime"
_STAGE = f"{_BUILD_PATH}/tmp/{_MACHINE}/docker-wasm"
_CONF = f"{_IMAGE_MNT_ROOT}/etc/docker/daemon.json"

# the distro's name on the data disk, as unkernel-guest's erofs.xsh gives it
_name = os.environ.get('UNKERNEL_DISTRO_NAME') or \
    re.sub(r'[^a-z0-9]', '', os.environ.get('GAIA_DISTRO', 'phobos').lower())

print("configuring Docker for the wasm kernel ...", color=Color.WHITE, bg_color=BgColor.GREEN)

# the runtime: unkernel's crun wrapper, installed by unkernel's install_tree
# (drops the license header, sets the mode)
_src = f"{_UNKERNEL_PATH}/guest/distro/debian/rootfs/{_RUNTIME}"
if not os.path.isfile(_src):
    Error_Out(f"{_src} not found (the kwemu recipe fetches unkernel)", Error.ENOENT)
if not os.path.exists(f"{_IMAGE_MNT_ROOT}/usr/bin/crun"):
    Error_Out(f"{_IMAGE_MNT_ROOT}/usr/bin/crun not found (crun is in targetDeps)", Error.ENOENT)
shutil.rmtree(_STAGE, ignore_errors=True)
os.makedirs(os.path.dirname(f"{_STAGE}/{_RUNTIME}"), exist_ok=True)
shutil.copy2(_src, f"{_STAGE}/{_RUNTIME}")
sudo -k bash -c @(f'. "{_UNKERNEL_PATH}/guest/lib/stage.sh" && install_tree "{_STAGE}" "{_IMAGE_MNT_ROOT}"')
shutil.rmtree(_STAGE, ignore_errors=True)

# daemon.json: these keys over what is there
_daemon = {}
if os.path.exists(_CONF):
    _daemon = json.loads(subprocess.run(["sudo", "-k", "cat", _CONF], check=True,
                                        capture_output=True, text=True).stdout or "{}")
_daemon.update({
    "data-root": f"/data/distros/{_name}/docker",
    "ip6tables": False,
    "default-cgroupns-mode": "host",
    "default-runtime": "kw-crun",
})
_daemon.setdefault("features", {})["containerd-snapshotter"] = False
_daemon.setdefault("runtimes", {})["kw-crun"] = {"path": f"/{_RUNTIME}"}

sudo -k mkdir -p @(os.path.dirname(_CONF))
echo @(json.dumps(_daemon, indent=4)) | sudo -k tee @(_CONF) > /dev/null
sudo -k chmod 644 @(_CONF)

print(f"Docker configured: {_CONF}", color=Color.WHITE, bg_color=BgColor.GREEN)
