# GL-BE3600 changelog

## be3600-next

Upstream: [perceival/openwrt-flint3@39aac304af](https://github.com/perceival/openwrt-flint3/commit/39aac304af38865f987b2a0aea1805c75ebcd03a).
Previous release: [be3600-20261223.2](https://github.com/SkeLLLa/openwrt-gl-be3600/releases/tag/be3600-20261223.2).

### GL-BE3600

- gl-be3600: build.sh -C: identify compilers by version, not mtime (99.97% ccache hits on a fresh tree) (07ea85a4d1)

## be3600-20261223.2

Upstream: [perceival/openwrt-flint3@39aac304af](https://github.com/perceival/openwrt-flint3/commit/39aac304af38865f987b2a0aea1805c75ebcd03a).

### GL-BE3600

- qualcommbe: ipq53xx: add GL.iNet Slate 7 (GL-BE3600) (4c288d223c)
- qualcommbe: gl-be3600: skip the devcoredump release script (27f434d431)
- qualcommbe: gl-be3600: complete bidirectional flashing between stock and OpenWrt (8681e7c93e)
- wifi-scripts: accept ubus_rpc_session in network.wireless calls (50dc0707c8)
- build: overlay SITE_FILES after files/ when set (328949e36b)
- gl-be3600: add build script, router profile and site customisation (40beb2d1eb)
- mac80211: ath12k: port GL-BE3600 patches onto flint3 as 895-904 (526102be69)
- gl-be3600: build.sh: mount the git dir of worktrees for getver.sh (f1ebd55a2a)
- README: GL-BE3600 port, branches, build.sh and site customisation (18c036c48c)
- qualcommbe: gl-be3600: keep the side-screen backlight off by default (e6c1fe913c)
- gl-be3600: flash and upstream-sync scripts, install/build docs, drop luci-mod-dashboard (e2f885b67b)
- gl-be3600: sites/ with basic, router and travel examples; ignore real sites and keys (eb670d63c0)
- gl-be3600: be3600-full profile (router + travel) and example-full site (0718da548d)
- sites: distinct image names for the router and full examples (b6babcb908)
- gl-be3600: flash.sh: check the board name gl.inet,gl-be3600 (6d6894760c)
- gl-be3600: interactive configure.sh, package groups, build.sh -m (menuconfig into the site) (51a282e95e)
- gl-be3600: map missing Vantage menu icons, re-applied after theme updates (0c45065b58)
- gl-be3600: GitHub Actions workflow to build images and publish a release (e3f19f8018)
- gl-be3600: drop upstream's OpenWrt CI workflows, keep them dropped on sync (9eceff0596)
- gl-be3600: date-based firmware version (YYYYMMDD) for builds and releases (01d09e8084)
- gl-be3600: release PR workflow with a generated CHANGELOG.md (5f4d71dd27)
- gl-be3600: flash.sh takes a verified NAND backup first; warn against other models' commands (#1) (05caa4dc63)
- gl-be3600: restore-mtd.sh compares a router with its NAND backup and restores boot partitions (b3ddd5bb6b)
- gl-be3600: build all release profiles in one tree with ccache kept between runs (c2dfafdf7d)
- gl-be3600: CI: make -j(nproc+1), current major versions of the actions (Node 24) (f2c183e6a0)
- gl-be3600: CI: grant the called release workflow actions: write (startup failure) (3d71a4ee3f)
- gl-be3600: version releases by the release PR's merge date, not its creation (dca99ffca7)
- gl-be3600: build.sh: copy the per-device manifest (openwrt-...-glinet_gl-be3600.manifest) (f24762e9c7)

## be3600-next

Upstream: [perceival/openwrt-flint3@39aac304af](https://github.com/perceival/openwrt-flint3/commit/39aac304af38865f987b2a0aea1805c75ebcd03a).

### GL-BE3600

- qualcommbe: ipq53xx: add GL.iNet Slate 7 (GL-BE3600) (4c288d223c)
- qualcommbe: gl-be3600: skip the devcoredump release script (27f434d431)
- qualcommbe: gl-be3600: complete bidirectional flashing between stock and OpenWrt (8681e7c93e)
- wifi-scripts: accept ubus_rpc_session in network.wireless calls (50dc0707c8)
- build: overlay SITE_FILES after files/ when set (328949e36b)
- gl-be3600: add build script, router profile and site customisation (40beb2d1eb)
- mac80211: ath12k: port GL-BE3600 patches onto flint3 as 895-904 (526102be69)
- gl-be3600: build.sh: mount the git dir of worktrees for getver.sh (f1ebd55a2a)
- README: GL-BE3600 port, branches, build.sh and site customisation (18c036c48c)
- qualcommbe: gl-be3600: keep the side-screen backlight off by default (e6c1fe913c)
- gl-be3600: flash and upstream-sync scripts, install/build docs, drop luci-mod-dashboard (e2f885b67b)
- gl-be3600: sites/ with basic, router and travel examples; ignore real sites and keys (eb670d63c0)
- gl-be3600: be3600-full profile (router + travel) and example-full site (0718da548d)
- sites: distinct image names for the router and full examples (b6babcb908)
- gl-be3600: flash.sh: check the board name gl.inet,gl-be3600 (6d6894760c)
- gl-be3600: interactive configure.sh, package groups, build.sh -m (menuconfig into the site) (51a282e95e)
- gl-be3600: map missing Vantage menu icons, re-applied after theme updates (0c45065b58)
- gl-be3600: GitHub Actions workflow to build images and publish a release (e3f19f8018)
- gl-be3600: drop upstream's OpenWrt CI workflows, keep them dropped on sync (9eceff0596)
- gl-be3600: date-based firmware version (YYYYMMDD) for builds and releases (01d09e8084)
- gl-be3600: release PR workflow with a generated CHANGELOG.md (5f4d71dd27)
- gl-be3600: flash.sh takes a verified NAND backup first; warn against other models' commands (#1) (05caa4dc63)
- gl-be3600: restore-mtd.sh compares a router with its NAND backup and restores boot partitions (b3ddd5bb6b)
- gl-be3600: build all release profiles in one tree with ccache kept between runs (c2dfafdf7d)
- gl-be3600: CI: make -j(nproc+1), current major versions of the actions (Node 24) (f2c183e6a0)
- gl-be3600: CI: grant the called release workflow actions: write (startup failure) (3d71a4ee3f)
- gl-be3600: version releases by the release PR's merge date, not its creation (dca99ffca7)

## be3600-20261223

Upstream: [perceival/openwrt-flint3@39aac304af](https://github.com/perceival/openwrt-flint3/commit/39aac304af38865f987b2a0aea1805c75ebcd03a).

### GL-BE3600

- qualcommbe: ipq53xx: add GL.iNet Slate 7 (GL-BE3600) (4c288d223c)
- qualcommbe: gl-be3600: skip the devcoredump release script (27f434d431)
- qualcommbe: gl-be3600: complete bidirectional flashing between stock and OpenWrt (8681e7c93e)
- wifi-scripts: accept ubus_rpc_session in network.wireless calls (50dc0707c8)
- build: overlay SITE_FILES after files/ when set (328949e36b)
- gl-be3600: add build script, router profile and site customisation (40beb2d1eb)
- mac80211: ath12k: port GL-BE3600 patches onto flint3 as 895-904 (526102be69)
- gl-be3600: build.sh: mount the git dir of worktrees for getver.sh (f1ebd55a2a)
- README: GL-BE3600 port, branches, build.sh and site customisation (18c036c48c)
- qualcommbe: gl-be3600: keep the side-screen backlight off by default (e6c1fe913c)
- gl-be3600: flash and upstream-sync scripts, install/build docs, drop luci-mod-dashboard (e2f885b67b)
- gl-be3600: sites/ with basic, router and travel examples; ignore real sites and keys (eb670d63c0)
- gl-be3600: be3600-full profile (router + travel) and example-full site (0718da548d)
- sites: distinct image names for the router and full examples (b6babcb908)
- gl-be3600: flash.sh: check the board name gl.inet,gl-be3600 (6d6894760c)
- gl-be3600: interactive configure.sh, package groups, build.sh -m (menuconfig into the site) (51a282e95e)
- gl-be3600: map missing Vantage menu icons, re-applied after theme updates (0c45065b58)
- gl-be3600: GitHub Actions workflow to build images and publish a release (e3f19f8018)
- gl-be3600: drop upstream's OpenWrt CI workflows, keep them dropped on sync (9eceff0596)
- gl-be3600: date-based firmware version (YYYYMMDD) for builds and releases (01d09e8084)
- gl-be3600: release PR workflow with a generated CHANGELOG.md (5f4d71dd27)
- gl-be3600: flash.sh takes a verified NAND backup first; warn against other models' commands (#1) (05caa4dc63)
- gl-be3600: restore-mtd.sh compares a router with its NAND backup and restores boot partitions (b3ddd5bb6b)

