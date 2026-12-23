# OpenWrt for the GL.iNet Slate 7 (GL-BE3600)

OpenWrt firmware for the **GL.iNet Slate 7 (GL-BE3600, BE3600)** Wi-Fi 7
travel router: Qualcomm **IPQ5332** (quad Cortex-A53), dual-band Wi-Fi 7
(on-SoC 2.4 GHz + QCN6432 5 GHz, ath12k), two 2.5 GbE ports, USB 3.0 and the
side touch screen. Target `qualcommbe/ipq53xx`, kernel 6.18.

A complete, buildable OpenWrt tree with:

- **image profiles** for a plain OpenWrt image, an extended one (USB modems,
  tethering, storage, VPN), a VPN/policy router, and router + travel in one;
- **`scripts/gl-be3600/build.sh`**, a one-command containerised build,
  **`configure.sh`**, an interactive package and settings picker, and
  **`flash.sh`**, a checked install over SSH;
- **site customisation**: bake your hostname, LAN, SSH keys, Wi-Fi defaults,
  extra packages, feeds and files into your own images.

Nothing here is in official OpenWrt: the `ipq53xx` subtarget is not upstream
yet, and the 5 GHz radio depends on an out-of-tree ath12k patch.

> [!WARNING]
> **Unofficial, community port. Not affiliated with, endorsed by or supported
> by GL.iNet or the OpenWrt project.** Provided as-is, with no warranty of any
> kind. Flashing third-party firmware can brick the device and may void the
> warranty. **Back up the NAND first** (`scripts/gl-be3600/backup-mtd.sh`):
> the `0:ART` partition holds the unit's radio calibration and MAC addresses
> and exists nowhere else.

> [!CAUTION]
> **Take a full NAND backup before you flash anything, and keep it off the
> router.** `flash.sh` takes one automatically when it finds none of this
> router under `backup/` ([Back up the NAND](#1-back-up-the-nand-before-the-first-install)).
> A bricked router can only be restored with a NAND programmer and the boot
> partitions *and* `0:ART` of that unit; without a backup there is nothing to
> write back.
>
> **Never run commands written for other GL.iNet models.** Their partition
> layouts differ: the GL-MT3000 region change
> (`echo US | dd of=/dev/mtdblock3 bs=1 seek=136`) overwrites `0:QSEE`, the
> TrustZone firmware, on the GL-BE3600 and bricks it
> ([#1](https://github.com/SkeLLLa/openwrt-gl-be3600/issues/1)). This port
> sets the Wi-Fi country from `0:ART` by itself; nothing needs writing.

## Branches

| Branch | Content |
|---|---|
| **`be3600`** (default) | The GL-BE3600 port: a short stack of commits on top of `master`. Build from this one |
| `master` | Upstream base, no BE3600 changes: [perceival/openwrt-flint3](https://github.com/perceival/openwrt-flint3) `flint3-be9300`, the IPQ53xx tree that follows OpenWrt main |
| `flint3-be9300` | Same as `master`, under upstream's name, so GitHub's **Sync fork** button can update it |

`be3600` is rebased onto `master` whenever `master` moves forward, so expect
force-pushes on it; update a clone with `git fetch && git reset --hard
origin/be3600` (or re-clone). The commits on top of `master` are the whole
port: `git log --oneline master..be3600`.

## Status

The port was brought up and tested on hardware by
[fivefold3](https://github.com/fivefold3/openwrt-gl-be3600) on an older
openwrt-flint3 base (`b12c854`, backports 7.2-rc4). This branch carries it
forward onto the current flint3 tree (backports 7.2, newer ath12k memory
handling); see [ath12k patches](#ath12k-patches). Report regressions in the
issue tracker.

| Area | State |
|---|---|
| Boot / install | GL-format factory image (stock local upgrade and U-Boot web recovery); UBI on NAND; `sysupgrade` between OpenWrt builds keeps settings; **back to stock** with `sysupgrade -n <stock>.bin` |
| Wi-Fi 2.4 GHz (IPQ5332 integrated radio, ath12k AHB) | Works. Calibration and MAC addresses from ART, board data for every GL variant |
| Wi-Fi 5 GHz (QCN6432, ath12k) | Works: AP, station, AP + station on one radio, multi-SSID, DFS, 160 MHz EHT (a Wi-Fi 6E client links at 2.4 Gbit/s and moves 1.4–1.6 Gbit/s TCP). Separate wiphy from 2.4 GHz. A firmware crash recovers both radios in about 2.5 s |
| Ethernet (PPE, 2× QCA8081) | Both ports at 2.5 Gbit/s; ~2.35 Gbit/s receive and transmit against a 2.5 GbE host |
| WireGuard | Software (no crypto offload on this SoC); the kernel's NEON ChaCha20/Poly1305 is used |
| USB 3.0 | SuperSpeed and high-speed devices, UAS |
| Fan | PWM, tachometer |
| Side screen (ST7789P3 76×284) + touch (CST816S) | `/dev/fb0`, backlight, `/dev/input/event0` with gesture keys. The backlight is **off by default** to save power; the extended image runs a spinner that turns it on (`uci set slate-spinner.main.enabled=0` to keep it off there too), or set a level by hand: `echo 8 > /sys/class/backlight/backlight/brightness` (0–11) |
| Buttons | Reset; the slide switch is `BTN_0` (`TYPE=switch`) |
| Cross-band MLO | Off by design: the two radios are separate wiphys |

### Known limitations

- **RTL8811AU (11ac) USB clients cannot associate on 5 GHz**: the QCN6432
  never sees their ACKs. Other clients tested are fine.
- **Board data covers GL's plain hardware variants only.** Suffixed variants
  (KCT, 33V, HP, LP) are untested.
- **No official package repository**; see [Adding packages](#adding-packages).
- **Both radios must use the same country**; mismatched countries evict a
  station after about 60 s.
- **Vantage LuCI theme 1.4 shows a blank page icon** for menu pages it does
  not know (newer LuCI pages and add-on apps). The images ship
  `/usr/libexec/vantage-glyphs`, which maps them to the theme's own icons on
  first boot and, from cron, again after a theme update. Without Vantage it
  does nothing.

## Hardware

| Block | Detail |
|---|---|
| SoC | Qualcomm IPQ5332 family (reports as IPQ5312), 4× Cortex-A53, board AP-MI04.1-C2 |
| RAM / flash | 1 GB DDR4 / Winbond W25N04KW 512 MB QSPI NAND (UBI), 128 KiB blocks, 2048 B pages |
| Wi-Fi 2.4 GHz | on-SoC 2×2 radio, ath12k over AHB |
| Wi-Fi 5 GHz | QCN6432 2×2 on an internal link owned by the SoC's Q6 (user PD 2); Linux sees a "hybrid" AHB device (register window from QMI, GIC MSIs), no host PCIe |
| Ethernet | 2× QCA8081 2.5GBASE-T on PPE ports 1 (LAN) and 2 (WAN) |
| USB | one USB 3.0 Type-A host port (dwc3) |
| Screen / touch | Sitronix ST7789P3 76×284 on SPI, PWM backlight / Hynitron CST816S on bit-banged I²C |
| Stock firmware | GL.iNet 4.x (QSDK, kernel 5.4); wireless firmware WLAN.WBE.1.4 |

OpenWrt writes only inside the `rootfs` UBI partition (492 MiB at 0x1200000).
`0:ART` (calibration + MACs, 2 MiB at 0x0b80000) is read, never written.

## Building

### Requirements

- Linux (x86_64) with **podman** or **docker**. `build.sh` builds its own
  Ubuntu 24.04 build container on first use, so no other build dependencies
  are needed on the host.
- About **25 GB** of free disk space and a few GB of RAM.
- Time: the first build compiles the toolchain, kernel and every package
  (roughly 1–2 hours on a desktop CPU); later builds reuse all of it and
  take minutes.

### Quick start

```sh
git clone https://github.com/SkeLLLa/openwrt-gl-be3600.git
cd openwrt-gl-be3600
scripts/gl-be3600/build.sh                      # plain OpenWrt image (profile be3600)
```

The images land in `out/be3600-<version>/`, where the version is the build
date (`YYYYMMDD`, or `-V` to set another); it is also in the file names,
`/etc/openwrt_release`, the banner and LuCI:

| File | Use |
|---|---|
| `openwrt-…-squashfs-factory.bin` | first install from the stock GL.iNet firmware, and U-Boot recovery |
| `openwrt-…-squashfs-sysupgrade.bin` | upgrades from OpenWrt (`flash.sh` picks this one) |
| `sha256sums`, `*.manifest`, `*.diffconfig` | checksums, the package list, the resolved configuration |

### Your own image

The quickest way is the interactive wizard:

```sh
scripts/gl-be3600/configure.sh
```

It asks for a profile and package groups (VPNs, policy routing, USB modems,
storage, ad blocking, SQM, …; [`package-groups`](scripts/gl-be3600/package-groups)),
lets you search the full package list and add single packages, can open
`make menuconfig` for anything else, asks the first-boot settings (hostname,
LAN, time zone, Wi-Fi, SSH key, root password), writes them as
`sites/<name>/`, checks that every package resolves and offers to build.

By hand:

1. Pick a profile (below) and an example site under [`sites/`](sites):

   | Example | Profile | For |
   |---|---|---|
   | `example-basic` | `be3600` | annotated template with every setting |
   | `example-router` | `be3600-router` | home or VPN/policy router on its own subnet, key-only SSH, Vantage theme |
   | `example-travel` | `be3600-extra` | travel router: 192.168.8.1 LAN, USB tethering and modems, travelmate |
   | `example-full` | `be3600-full` | router + travel in one, Vantage theme |

2. Copy it and edit the copy:

   ```sh
   cp -r sites/example-router sites/home        # sites/home/ is ignored by git
   $EDITOR sites/home/site.conf                 # hostname, LAN, time zone, Wi-Fi ...
   cp ~/.ssh/id_ed25519.pub sites/home/authorized_keys   # key-only SSH login
   ```

3. Build:

   ```sh
   scripts/gl-be3600/build.sh -p be3600-router -s home
   ```

   Images land in `out/be3600-router-<SITE_NAME>-<version>/`.

`build.sh` updates and installs the feeds, resolves the profile plus the
site's packages and **fails if `make defconfig` dropped a requested package**
(a typo or a missing feed) instead of silently leaving it out.

| Option | |
|---|---|
| `-p PROFILE` | `configs/PROFILE.config` (default `be3600`) |
| `-s SITE` | site directory, see [Site customisation](#site-customisation) |
| `-o OUT` | output directory (default `./out`) |
| `-j JOBS` | parallel jobs (default `nproc`) |
| `-n` | native build, no container (the host then needs OpenWrt's [build dependencies](https://openwrt.org/docs/guide-developer/toolchain/install-buildsystem)) |
| `-c` | only resolve the configuration (`.config`), do not build |
| `-m` | open `make menuconfig` on profile + site and save the package changes to the site's `packages.config` (needs `-s`) |

### Profiles

| Profile | Contents |
|---|---|
| `be3600` | What an OpenWrt release image contains: target defaults, the device's hardware packages (Wi-Fi driver, firmware and board data, fan) and LuCI |
| `be3600-extra` | `be3600` plus USB modems (QMI, MBIM, NCM, PPP, ECM/RNDIS), tethering and USB Ethernet, USB storage and Samba, WireGuard and OpenVPN, tools, HTTPS LuCI and the side-screen spinner |
| `be3600-router` | `be3600` plus WireGuard, policy-based routing (`pbr`, `dnsmasq-full` nftsets), NetBird, travelmate, full `wpad`, watchcat, HTTPS LuCI and the rpcd/ubus modules Home Assistant's OpenWrt integrations use |
| `be3600-full` | `be3600-router` and `be3600-extra` in one (VPN/policy router + travel: USB modems, tethering, storage, OpenVPN, tools), without the spinner so the screen stays off |
| `be3600-debug` | `be3600` with ath12k debug messages, `ip-full` and `iperf3`. Not for daily use |

### Site customisation

A site personalises images without touching the tree. `-s` takes a name
under `sites/` or any directory, so a site can also live outside the tree.
All files are optional:

| File | Effect |
|---|---|
| `site.conf` | First-boot settings: image name (`SITE_NAME`), hostname, time zone, LAN address and domain, SSH key-only login, root password hash, Wi-Fi country, SSIDs and key |
| `authorized_keys` | Installed as `/etc/dropbear/authorized_keys` |
| `packages.config` | `CONFIG_PACKAGE_…=y` lines on top of the profile |
| `feeds.conf` | Extra feeds appended to `feeds.conf.default` (e.g. a LuCI theme) |
| `files/` | Copied into the image root after the tree's `files/` |

Settings from `site.conf` are applied once, on first boot (and for the 5 GHz
radio once it registers, about 30 s later); later changes on the router are
kept. **Everything in a site ends up in the image in clear text**: keep
passphrases and private keys (WireGuard!) out of images you share, and
configure VPN keys on the router after flashing. Git tracks only the
`sites/example-*` directories: your own sites, and any `authorized_keys`,
`*.key`, `*.pem`, `*.psk` or `*.secret` file under `sites/`, are ignored
(`sites/.gitignore`). See [`sites/README.md`](sites/README.md).

### By hand

Without the script, as any OpenWrt tree:

```sh
./scripts/feeds update -a && ./scripts/feeds install -a
cp configs/be3600.config .config
make defconfig
make -j$(nproc)
```

`EXTRA_IMAGE_NAME=<name>` prefixes the image file names. Images land in
`bin/targets/qualcommbe/ipq53xx/`.

### On GitHub Actions

Releases go through a release PR, like release-please. Every push to
`be3600` refreshes one open PR, **release: be3600-next**, that adds the
release's entry to [`CHANGELOG.md`](CHANGELOG.md): the port's new commits and
the upstream commits since the last release
([`scripts/gl-be3600/release-notes.sh`](scripts/gl-be3600/release-notes.sh)).
Merging it, with any merge method, dates the release by the merge:
`be3600-YYYYMMDD` (UTC; `.2`, `.3`, … when that day already has a release).
A bot commit renames the changelog entry to that version, and `be3600` and
`be3600-full` are built from it and published with the entry as the release
notes. When nothing changed since the last release, the PR is closed.

The build itself is
[`.github/workflows/gl-be3600-release.yml`](.github/workflows/gl-be3600-release.yml):
`build.sh -n` on a standard GitHub-hosted runner. It also runs on a pushed
`be3600-YYYYMMDD` tag, and from **Actions → GL-BE3600 release → Run
workflow** with any profiles, an optional site from `sites/` and a version
(default: today; a second run the same day gets `YYYYMMDD.2`). Standard
runners are free for public repositories, and the jobs skip themselves if the
repository is private, so a fork can run it at no cost. All profiles build in
one job and one tree, smallest first, so the toolchain, kernel and shared
packages are built once; compiles go through ccache (`build.sh -C`), kept
between runs. The first build takes a few hours, later ones much less.

### Updating

```sh
git fetch origin && git reset --hard origin/be3600   # discards local commits
scripts/gl-be3600/build.sh -p <profile> -s home
```

Maintainers bring the base up to date with
`scripts/gl-be3600/sync-upstream.sh -r`: it fetches upstream, fast-forwards
`master` and `flint3-be9300`, rebases `be3600` and prints the push commands.

## Installing

### 1. Back up the NAND (before the first install)

**Do this before flashing anything.** The `0:ART` partition holds this unit's
radio calibration, MAC addresses and region and exists nowhere else; the boot
partitions (`0:SBL1`, `0:QSEE`, …) are what a NAND programmer needs to bring
a bricked router back. With the router on stock firmware (192.168.8.1, the
stock admin password) or on OpenWrt:

```sh
scripts/gl-be3600/backup-mtd.sh 192.168.8.1
```

It reads every partition in `/proc/mtd` (about 510 MB, a few minutes, one
password prompt), checks each copy against a sha256 taken on the router, and
writes `backup/gl-be3600-<ART hash>-<date>/` with `mtd<N>_<name>.bin`,
`SHA256SUMS` and `proc-mtd.txt`. It never overwrites an earlier backup, and
`backup/` is ignored by git. Copy it off the PC too.

`flash.sh` checks for a backup of the router it is about to flash (matched by
its `0:ART`) and runs `backup-mtd.sh` first when there is none; `-B` skips
that, for a backup kept elsewhere. To put partitions back from it, see
[Restoring partitions from the backup](#restoring-partitions-from-the-backup).

### 2. From the stock GL.iNet firmware

1. Check the image: `sha256sum -c sha256sums` in the build's output
   directory (an "image not found" line for files you did not copy is fine).
2. In the GL.iNet web interface (http://192.168.8.1): **System → Upgrade →
   Local Upgrade**, upload `…-squashfs-factory.bin`, turn **Keep Settings
   off**, and install.
3. Wait about three minutes. The router comes back at **192.168.1.1** (or the
   site's `LAN_IPADDR`).

### 3. Upgrading from OpenWrt

```sh
scripts/gl-be3600/flash.sh 192.168.1.1                    # newest build under ./out, keeps settings
scripts/gl-be3600/flash.sh -n 192.168.1.1 out/<build>/    # a given build, wipes settings
```

`flash.sh` makes sure `backup/` has a NAND backup of this router (taking one
if not), checks the image against `sha256sums`, the router's board name,
the copy on the router and `sysupgrade --test`, asks for confirmation and
then runs `sysupgrade`. Settings are kept unless `-n` is given; use `-n` to
apply a changed site's first-boot settings. By hand:

```sh
scp -O out/<build>/*-sysupgrade.bin root@192.168.1.1:/tmp/fw.bin
ssh root@192.168.1.1 sysupgrade [-n] /tmp/fw.bin
```

`sysupgrade` refuses a FIT without a `ubi` section (such as a bare kernel
`.itb`): written that way it would land in the kernel UBI volume and leave
the device unbootable.

### Back to stock

With a stock GL.iNet image (`be3600-<version>.bin` from
https://dl.gl-inet.com/router/be3600/):

```sh
scripts/gl-be3600/flash.sh 192.168.1.1 be3600-<version>.bin   # always wipes settings
```

The FIT's `ubi` section is written with `ubiformat`, as the stock firmware
does; OpenWrt settings are never carried over.

### Recovery (U-Boot web recovery)

Works whatever is installed. Power off, hold reset, apply power and keep
holding until the recovery mode starts. Set the PC to 192.168.1.2/24, browse
to http://192.168.1.1, upload `…-squashfs-factory.bin` or a stock `.bin`, and
wait about three minutes.

### Restoring partitions from the backup

When a boot partition (`0:QSEE`, `0:SBL1`, …) was overwritten but the router
**still runs**, do not reboot: put it back from the NAND backup first.

```sh
scripts/gl-be3600/restore-mtd.sh 192.168.1.1 backup/gl-be3600-<…>/          # compare only: lists what differs
scripts/gl-be3600/restore-mtd.sh 192.168.1.1 backup/gl-be3600-<…>/ 0:QSEE   # restore it
```

Without a partition it only compares and writes nothing. To restore, it
checks the backup against its `SHA256SUMS`, that the partition table matches,
and that the backup is this router's (by `0:ART`; `-f` overrides this, for
restoring a damaged `0:ART` itself). It skips partitions that already match,
asks for confirmation, writes each one with `mtd write` and reads it back.
Reboot only after every partition reads back as ok: a power cut during a
write leaves the router unbootable. The rootfs (UBI) partition is refused
because the router runs from it; use sysupgrade or the U-Boot recovery above
for that. OpenWrt marks `0:art` read-only, so restore that one from the stock
firmware. A router that no longer boots needs a NAND programmer.

### First boot

Without a site: LAN hands out DHCP from 192.168.1.1, WAN takes its address by
DHCP, `ssh root@192.168.1.1` with no password; set one with `passwd` (LuCI
is open until then). Both radios are present but disabled, as OpenWrt does by
default, and take the country code stored in ART. With a site, its
`site.conf` settings apply instead.

## Adding packages

There is no OpenWrt.org package repository for this target, and kernel
modules only load on the kernel they were built with. Build packages from
this tree: add them to a site's `packages.config` (they survive `sysupgrade`),
or set `CONFIG_PACKAGE_<name>=m`, run `make package/<name>/compile` and
install the `.apk` with `apk add --allow-untrusted`. Find names with
`./scripts/feeds search <word>`.

## ath12k patches

The BE3600-specific ath12k patches are numbered **895–904**, after every
patch of the base tree, so that rebasing onto a new `master` never
interleaves with upstream's own numbering:

| Patch | Purpose |
|---|---|
| `895` | legacy SMEM user-PD boot info (`qcom,legacy-userpd-bootinfo`) for WLAN.WBE.1.4 firmware |
| `896` | legacy user-PD host DDR and DT board-data offset: without a named `host-ddr-mem` region, host DDR and board data come from the firmware region at `qcom,bdf-address-offset` |
| `900` | QCN6432 "hybrid bus" support (user PD 2, register window over QMI, static windows, platform MSIs, crash recovery). Generated by `scripts/gl-be3600/gen-qcn6432-patch.py` against the fully patched source; regenerate after a mac80211 bump |
| `901` | radio MAC addresses from the device tree (ART nvmem cell) |
| `902` | do not drop a fw-stats event when an AP vdev has no peer (AP + station on one radio) |
| `903` | do not touch freed TX bank profiles after a failed recovery |
| `904` | spread the AHB data-path interrupts over the CPUs |

After a rebase, check them with
`make package/kernel/mac80211/{clean,prepare} V=s` (note: `QUILT=1` sets up
the series without applying it).

## Firmware and board data

`files/lib/firmware/ath12k/{IPQ5332,QCN6432}/hw1.0/` holds the WLAN.WBE.1.4
firmware as shipped in the GL.iNet firmware's `wifi_fw` volume. Both
`board-2.bin` containers are built by `scripts/gl-be3600/gen-qcn6432-board2.py`
from GL's stock `bdwlan.b*` files. Calibration is not in the image; it is
read from the unit's ART partition at boot. These are Qualcomm / GL.iNet
proprietary binaries redistributed as found in the stock firmware; no
licence is claimed for them.

## Credits

- [fivefold3/openwrt-gl-be3600](https://github.com/fivefold3/openwrt-gl-be3600):
  the GL-BE3600 port itself (device tree, QCN6432 support, drivers, images).
- [Beaverfffan](https://github.com/Beaverfffan): OpenWrt ↔ stock flashing in
  both directions.
- [perceival/openwrt-flint3](https://github.com/perceival/openwrt-flint3) and
  [JiaY-shi/openwrt](https://github.com/JiaY-shi/openwrt): the IPQ53xx tree
  this is based on.

## License

OpenWrt is GPL-2.0 (see `COPYING` and `LICENSES/`); the device tree, patches
and scripts added here are under the same terms as the files they extend.
