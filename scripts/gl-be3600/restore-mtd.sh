#!/usr/bin/env bash
# Restore partitions of a GL-BE3600 from a backup-mtd.sh backup, over SSH.
# Works on the stock firmware or on OpenWrt, while the router still boots.
#
#   scripts/gl-be3600/restore-mtd.sh [-y] [-f] [[root@]ROUTER] BACKUP_DIR [PARTITION...]
#
#   ROUTER       default 192.168.1.1 (OpenWrt); the stock firmware is 192.168.8.1
#   BACKUP_DIR   a backup-mtd.sh directory (backup/gl-be3600-...)
#   PARTITION    a name from /proc/mtd (0:QSEE, 0:art, ...; any case) or mtdN.
#                Without one, only compares: lists the partitions that differ
#                from the backup, and writes nothing.
#   -y           do not ask for confirmation
#   -f           restore even though the backup's 0:ART does not match the
#                router's (another unit's backup, or the router's own 0:ART is
#                damaged and being restored)
#
# Before writing: checks the backup against its SHA256SUMS, that it belongs
# to this router (0:ART), that sizes match, and skips partitions already equal
# to the backup. Each partition is written with `mtd write` and read back.
#
# The large UBI partition (rootfs) is refused: the router runs from it. Use
# sysupgrade or the U-Boot web recovery for that (README.md). A router that
# no longer boots needs a NAND programmer instead.
#
# Writing boot partitions is dangerous: a power cut while writing one leaves
# the router unbootable. Restore only what is damaged.
set -euo pipefail

YES=0 FORCE=0
usage() { sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit "${1:-0}"; }
while getopts "yfh" o; do
	case $o in y) YES=1 ;; f) FORCE=1 ;; h) usage ;; *) usage 1 ;; esac
done
shift $((OPTIND - 1))
die() { echo "restore-mtd.sh: $*" >&2; exit 1; }

# [ROUTER] BACKUP_DIR [PARTITION...]: the router is optional when the first
# argument is the backup directory
R=192.168.1.1
[ $# -ge 1 ] || usage 1
[ -d "$1" ] || { R=$1; shift; }
[ $# -ge 1 ] || usage 1
DIR=$1; shift
case "$R" in *@*) ;; *) R="root@$R" ;; esac
[ -f "$DIR/SHA256SUMS" ] && [ -f "$DIR/proc-mtd.txt" ] ||
	die "$DIR is not a complete backup-mtd.sh backup (no SHA256SUMS or proc-mtd.txt)"

ctl="${TMPDIR:-/tmp}/gl-be3600-ssh-%C"
SSHO=(-o ConnectTimeout=10 -o ControlMaster=auto -o "ControlPath=$ctl" -o ControlPersist=300)
SSH=(ssh "${SSHO[@]}" "$R")

table() { sed -n 's/^mtd\([0-9]*\): \([0-9a-f]*\) [0-9a-f]* "\(.*\)"$/\1 \2 \3/p'; }
file() { echo "mtd$1_$(tr ':/' '__' <<<"$2").bin"; }
big() { [ $((16#$1)) -gt $((64 * 1024 * 1024)) ]; }
mine=$(table < "$DIR/proc-mtd.txt")
theirs=$("${SSH[@]}" 'cat /proc/mtd' | table) || die "cannot reach $R over SSH"
# labels differ in case between stock (0:ART) and OpenWrt (0:art)
[ "${mine,,}" = "${theirs,,}" ] ||
	die "the router's partition table differs from the backup's ($DIR/proc-mtd.txt): not this model or layout"
echo "router:   $R ($("${SSH[@]}" 'cat /tmp/sysinfo/board_name 2>/dev/null || echo unknown board'))"
echo "backup:   $DIR"

# checksums on the router, boot partitions only (the UBI one is live)
small=$(while read -r n size name; do big "$size" || printf '%s ' "$n"; done <<<"$mine")
remote=$("${SSH[@]}" "for i in $small; do echo \"\$i \$(sha256sum /dev/mtd\$i | cut -d' ' -f1)\"; done")
rsum() { awk -v n="$1" '$1 == n { print $2 }' <<<"$remote"; }
bsum() { awk -v f="$1" '$2 == f { print $1 }' "$DIR/SHA256SUMS"; }

read -r art _ art_name < <(awk 'tolower($3) == "0:art"' <<<"$mine") || true
[ -n "${art:-}" ] || die "no 0:ART partition in the backup"
if [ "$(rsum "$art")" = "$(bsum "$(file "$art" "$art_name")")" ]; then
	echo "identity: 0:ART matches: this router's backup"
	same_unit=1
else
	echo "identity: 0:ART DIFFERS: another router's backup, or this router's 0:ART is damaged"
	same_unit=0
fi

# no partitions: compare only
if [ $# = 0 ]; then
	echo
	printf '%-6s %-16s %s\n' MTD NAME STATE
	while read -r n size name; do
		if big "$size"; then state="live UBI, not compared"
		elif [ "$(rsum "$n")" = "$(bsum "$(file "$n" "$name")")" ]; then state=same
		else state="DIFFERS"
		fi
		printf '%-6s %-16s %s\n' "mtd$n" "$name" "$state"
	done <<<"$mine"
	exit 0
fi

# resolve the partitions to restore
todo=""
for p in "$@"; do
	m=$(awk -v p="$p" 'tolower($3) == tolower(p) || "mtd" $1 == p' <<<"$mine")
	[ -n "$m" ] || die "no partition '$p' (see $DIR/proc-mtd.txt)"
	read -r n size name <<<"$m"
	big "$size" && die "$name is the live UBI partition: restore it with sysupgrade or the U-Boot recovery"
	f=$DIR/$(file "$n" "$name")
	[ -f "$f" ] || die "the backup has no $(basename "$f")"
	[ "$(stat -c %s "$f")" = $((16#$size)) ] || die "$(basename "$f") is not the size of $name"
	[ "$(sha256sum "$f" | cut -d' ' -f1)" = "$(bsum "$(basename "$f")")" ] ||
		die "$(basename "$f") does not match the backup's SHA256SUMS: damaged backup"
	if [ "$(rsum "$n")" = "$(bsum "$(basename "$f")")" ]; then
		echo "skip:     mtd$n ($name) already matches the backup"
		continue
	fi
	todo+="$n "
done
[ -n "$todo" ] || { echo "nothing to restore"; exit 0; }
if [ "$same_unit" = 0 ]; then
	# restoring the router's own damaged 0:ART from its backup is the one
	# legitimate mismatch; anything else needs -f
	[ "$FORCE" = 1 ] || die "the backup's 0:ART does not match this router; -f to restore anyway"
	echo "warning:  restoring from a backup whose 0:ART does not match (-f)"
fi

echo
echo "to write:"
for n in $todo; do
	read -r _ size name < <(awk -v n="$n" '$1 == n' <<<"$mine")
	echo "  mtd$n ($name, $((16#$size / 1024)) KiB)"
done
echo "A power cut while writing a boot partition leaves the router unbootable."
if [ "$YES" = 0 ]; then
	read -r -p "Write these partitions on $R now? [y/N] " a
	[ "$a" = y ] || [ "$a" = Y ] || { echo "aborted"; exit 1; }
fi

for n in $todo; do
	read -r _ size name < <(awk -v n="$n" '$1 == n' <<<"$mine")
	f=$DIR/$(file "$n" "$name"); want=$(bsum "$(basename "$f")")
	echo "== mtd$n ($name)"
	scp -O -q "${SSHO[@]}" "$f" "$R:/tmp/restore-mtd.bin"
	[ "$("${SSH[@]}" 'sha256sum /tmp/restore-mtd.bin' | cut -d' ' -f1)" = "$want" ] ||
		die "the copy on the router differs; mtd$n not written"
	if ! "${SSH[@]}" "mtd write /tmp/restore-mtd.bin /dev/mtd$n"; then
		"${SSH[@]}" 'rm -f /tmp/restore-mtd.bin' || true
		die "mtd write failed for mtd$n ($name); nothing was verified. If the partition is read-only (OpenWrt marks 0:art read-only), restore it from the stock firmware instead"
	fi
	"${SSH[@]}" 'rm -f /tmp/restore-mtd.bin'
	got=$("${SSH[@]}" "sha256sum /dev/mtd$n" | cut -d' ' -f1)
	[ "$got" = "$want" ] || die "mtd$n ($name) reads back differently from the backup: do not reboot, retry"
	echo "ok:       mtd$n ($name) restored and verified"
done
echo "done. Reboot only once every partition you restored reads back as ok."
