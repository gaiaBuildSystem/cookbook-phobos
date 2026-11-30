---
name: phobos-github
description: Answer questions about how this PhobOS system works, is built or is configured by searching the Gaia/PhobOS source on GitHub with the `gaia` MCP server.
---
# PhobOS source lookup

Use this skill when a request is about PhobOS itself: how a part of this system was built, why a
file, service or package is there, what a PhobOS-specific tool does, which version is in use, how
to change or rebuild something, or which boards are supported. Generic Linux, Debian or Docker
questions do not need it. Toradex products and Torizon Cloud go to the `toradexdev` server.

Do not answer PhobOS-specific questions from memory. The system is built from recipes on GitHub,
so look them up with the `gaia` MCP tools before you answer. The source is for you to understand
the system; the user only needs the answer.

## Where to look

Everything is in the `gaiaBuildSystem` GitHub organization:

| Topic | Repository and path |
|---|---|
| Recipes for the PhobOS image (services, configs, splash, docker, users) | `cookbook-phobos`, `cookbook/recipes-*/` |
| OSTree, OTA, Aktualizr, greenboot, device tree, compose updates | `cookbook-phobos`, `cookbook/recipes-update/` |
| Torizon pairing, remote access (rac), provisioning | `cookbook-phobos`, `cookbook/recipes-toradex/` |
| Debian base, apt sources, systemd setup | `cookbook-phobos`, `cookbook/recipes-debian/` |
| Image definition per board (`distro-phobos-<machine>.json`) | `cookbook-phobos`, repository root |
| Build engine, `bitcook`, recipe format | `gaia` (also `docs/`) |
| Board support: bootloader, kernel, firmware | `cookbook-nxp`, `cookbook-rpi`, `cookbook-synaptics`, `cookbook-qcom`, `cookbook-intel`, `cookbook-tegra` |
| Which repos and revisions make a build | `manifests` |
| Released images and release notes | `phobos-releases` |
| This AI shell | `kochlos` |
| Other components | `greenboot`, `mars`, `rac`, `aktualizr`, `Pergamos` (container images) |

## PhobOS tools on this device

Users often need these tools. For how to use one, read its repository's `README.md` (and the source
when the README is not enough), and check `<tool> help` on the device:

| Tool | What it is for | Repository |
|---|---|---|
| `mars` | Change the read-only system: development mode, commit, deploy, rollback, deployment status | `mars` |
| `aqui` | Announces the device on the local network so its IP can be found | `cookbook-phobos`, `cookbook/recipes-dev/aqui/` |
| `greenboot` | Health checks at boot, rolls back an update that fails them | `greenboot` |
| `rac` | Torizon remote access | `rac` |
| `kochlos` | This AI shell | `kochlos` |

A recipe is a folder with a `<name>.json` (metadata: version, source, deps) and the `.xsh`/`.py`
scripts it lists. To learn where something on this system came from, search for its path or name,
then read the recipe that installs it.

## How to search

1. Find the local facts first when they help: `cat /etc/os-release` (version), `uname -m`,
   `hostname`, the file or service in question.
2. Search code in the organization, for example `gaia.search_code` with
   `query: "org:gaiaBuildSystem kochlos-torizon.service"` or
   `query: "org:gaiaBuildSystem repo:gaiaBuildSystem/cookbook-phobos greenboot"`.
3. Read the matching file with `gaia.get_file_contents` (`owner: gaiaBuildSystem`, `repo`, `path`).
   Read the recipe's `.json` and the scripts it lists, not just the search snippet.
4. For bugs, known issues or recent changes, search issues, pull requests and commits of the repo
   (`gaia.search_issues`, `gaia.list_commits`); for versions, the releases of `phobos-releases`.
5. If nothing matches, say so, and say what you searched, instead of guessing.

Only read with these tools. Do not create issues, pull requests, branches or comments unless
the user asks for it.

## Answer

The user is using the device, not building the OS. Explain in a few plain lines what the thing
does and how to use it on this system, based on what you read in the source, and give the command
to run when there is one. Do not mention repositories, recipes, file links or build internals
unless the user asks how the system is built or where something comes from.

Remember that the root filesystem is managed by OSTree and is read-only. When the user wants to
install packages or change system files, use `mars`: `mars dev` to unlock it, make the change (for
example `apt install`), then `mars commit`, `mars deploy` and `reboot` to keep it. `mars status`
shows the state and `mars rollback` goes back. Settings in `/etc` and data in `/var` persist
without this, and apps can also run in containers.
