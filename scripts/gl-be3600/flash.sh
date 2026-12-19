#!/usr/bin/env bash
# Install a build on a GL-BE3600 that already runs OpenWrt, over SSH.
#
#   scripts/gl-be3600/flash.sh [-n] [-y] [root@]ROUTER [IMAGE | BUILD_DIR]
#
#   ROUTER      address of the router, e.g. 192.168.1.1
#   IMAGE       a ...-squashfs-sysupgrade.bin, or a factory.bin to go back
#               to stock (a GL.iNet be3600-<version>.bin)
#   BUILD_DIR   a build.sh output directory (default: the newest under ./out)
#   -n          do not keep settings (sysupgrade -n); always used for stock
#   -y          do not ask for confirmation
#
# Checks before writing anything: the image's sha256 against the build's
# sha256sums, the router's board name, the copy on the router, and
# `sysupgrade --test`. From the stock GL.iNet firmware, use its web
# interface (Upgrade → Local Upgrade, "keep settings" off) with the
# factory.bin instead; see README.md.
set -euo pipefail

KEEP=1 YES=0
while getopts "nyh" o; do
	case $o in
	n) KEEP=0 ;; y) YES=1 ;; h) sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; *) exit 1 ;;
	esac
done
shift $((OPTIND - 1))
[ $# -ge 1 ] || { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

die() { echo "flash.sh: $*" >&2; exit 1; }
R=$1; case "$R" in *@*) ;; *) R="root@$R" ;; esac
SRC=${2:-$(ls -1dt out/*/ 2>/dev/null | head -n1)}
[ -n "$SRC" ] || die "no image given and no build under ./out"

if [ -d "$SRC" ]; then
	IMG=$(ls "$SRC"/*-squashfs-sysupgrade.bin 2>/dev/null | head -n1)
	[ -n "$IMG" ] || die "no *-squashfs-sysupgrade.bin in $SRC"
else
	IMG=$SRC
fi
[ -f "$IMG" ] || die "$IMG not found"
SUMS=$(dirname "$IMG")/sha256sums
SUM=$(sha256sum "$IMG" | cut -d' ' -f1)
if [ -f "$SUMS" ]; then
	grep -q "^$SUM  *$(basename "$IMG")\$" "$SUMS" ||
		die "$(basename "$IMG") does not match $SUMS: corrupt or rebuilt image"
	echo "image:    $(basename "$IMG") (sha256 matches sha256sums)"
else
	echo "image:    $(basename "$IMG") (no sha256sums next to it; sha256 $SUM)"
fi
case "$(basename "$IMG")" in *factory*|be3600-*) KEEP=0 ;; esac

SSH=(ssh -o ConnectTimeout=10 "$R")
board=$("${SSH[@]}" 'cat /tmp/sysinfo/board_name 2>/dev/null') || die "cannot reach $R over SSH"
[ "$board" = "gl.inet,gl-be3600" ] || die "$R reports board '$board', not gl.inet,gl-be3600"
"${SSH[@]}" '[ ! -e /etc/glversion ]' ||
	die "$R runs the stock GL.iNet firmware: install the factory.bin from its web interface"
echo "router:   $R ($("${SSH[@]}" '. /etc/openwrt_release; echo "$DISTRIB_DESCRIPTION"'))"
echo "settings: $([ "$KEEP" = 1 ] && echo kept || echo "WIPED (sysupgrade -n)")"

echo "== copying"
scp -O -q "$IMG" "$R:/tmp/fw.bin"
[ "$("${SSH[@]}" 'sha256sum /tmp/fw.bin' | cut -d' ' -f1)" = "$SUM" ] ||
	die "the copy on the router differs; not flashing"

flags=""; [ "$KEEP" = 1 ] || flags="-n"
echo "== sysupgrade --test"
"${SSH[@]}" "sysupgrade --test $flags /tmp/fw.bin" || die "sysupgrade --test refused the image (left in /tmp/fw.bin)"

if [ "$YES" = 0 ]; then
	read -r -p "Flash $R now? The router reboots and is gone for ~3 minutes. [y/N] " a
	[ "$a" = y ] || [ "$a" = Y ] || { "${SSH[@]}" 'rm -f /tmp/fw.bin'; echo "aborted"; exit 1; }
fi
echo "== flashing (the SSH session ends when the router reboots)"
"${SSH[@]}" "sysupgrade $flags /tmp/fw.bin" || true
echo "done: wait ~3 minutes, then ssh $R"
