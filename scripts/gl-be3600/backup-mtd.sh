#!/usr/bin/env bash
# Full NAND backup of a GL-BE3600 over SSH, taken from the PC. Works on the
# stock firmware (with the stock root password) or on OpenWrt.
#
#   scripts/gl-be3600/backup-mtd.sh [-o DIR] [[root@]ROUTER]
#
#   ROUTER   default 192.168.1.1 (OpenWrt); the stock firmware is 192.168.8.1
#   -o DIR   where to write (default: backup/gl-be3600-<ART sha256, 12>-<date>
#            in the repository); must not exist yet
#
# Reads every partition in /proc/mtd (about 510 MB, a few minutes) and checks
# each copy against a sha256 taken on the router. Writes mtd<N>_<name>.bin,
# SHA256SUMS and proc-mtd.txt. One SSH connection, so one password prompt.
#
# 0:ART holds this unit's radio calibration, MAC addresses and region and
# exists nowhere else; 0:QSEE and the other boot partitions are what a NAND
# programmer needs to unbrick the router. Keep the backup somewhere safe.
# scripts/gl-be3600/flash.sh takes one automatically when it finds none;
# scripts/gl-be3600/restore-mtd.sh puts partitions back from it.
set -euo pipefail

TOP=$(cd "$(dirname "$0")/../.." && pwd)
OUT=""
usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
while getopts "o:h" o; do
	case $o in o) OUT=$OPTARG ;; h) usage ;; *) usage 1 ;; esac
done
shift $((OPTIND - 1))
[ $# -le 1 ] || usage 1
die() { echo "backup-mtd.sh: $*" >&2; exit 1; }

R=${1:-192.168.1.1}; case "$R" in *@*) ;; *) R="root@$R" ;; esac
ctl="${TMPDIR:-/tmp}/gl-be3600-ssh-%C"
SSH=(ssh -o ConnectTimeout=10 -o ControlMaster=auto -o "ControlPath=$ctl" -o ControlPersist=300 "$R")

"${SSH[@]}" 'cat /proc/mtd' > "${TMPDIR:-/tmp}/proc-mtd.$$" || die "cannot reach $R over SSH"
mtd=$(cat "${TMPDIR:-/tmp}/proc-mtd.$$"); rm -f "${TMPDIR:-/tmp}/proc-mtd.$$"
# mtd11: 00200000 00020000 "0:ART"   (OpenWrt labels it "0:art")
parts=$(sed -n 's/^mtd\([0-9]*\): \([0-9a-f]*\) [0-9a-f]* "\(.*\)"$/\1 \2 \3/p' <<<"$mtd")
art=$(awk 'tolower($3) == "0:art" { print $1 }' <<<"$parts")
[ -n "$art" ] || die "$R has no 0:ART partition: not a GL-BE3600?"
echo "router:   $R ($("${SSH[@]}" 'cat /tmp/sysinfo/board_name 2>/dev/null || echo unknown board'))"

echo "== checksums on the router (the large rootfs takes a minute)"
remote=$("${SSH[@]}" "for i in $(awk '{ printf "%s ", $1 }' <<<"$parts"); do echo \"\$i \$(sha256sum /dev/mtd\$i | cut -d' ' -f1)\"; done") ||
	die "reading the partitions on the router failed"
art_sum=$(awk -v n="$art" '$1 == n { print $2 }' <<<"$remote")
[ ${#art_sum} = 64 ] || die "could not read 0:ART (mtd$art) on the router"

[ -n "$OUT" ] || OUT="$TOP/backup/gl-be3600-${art_sum:0:12}-$(date +%Y%m%d-%H%M%S)"
[ ! -e "$OUT" ] || die "$OUT already exists; not overwriting a backup"
mkdir -p "$OUT"
echo "$mtd" > "$OUT/proc-mtd.txt"

file() { echo "mtd$1_$(tr ':/' '__' <<<"$2").bin"; }
small="" big=""
while read -r n size name; do
	if [ $((16#$size)) -le $((64 * 1024 * 1024)) ]; then
		small+="$n "
	else
		big+="$n "
		echo "== mtd$n ($name, $((16#$size / 1048576)) MiB, streamed)"
		"${SSH[@]}" "cat /dev/mtd$n" > "$OUT/$(file "$n" "$name")"
	fi
done <<<"$parts"
echo "== boot partitions ($small) via router RAM"
"${SSH[@]}" "set -e; d=/tmp/mtdbak.\$\$; mkdir \$d; cd \$d
	for n in $small; do cat /dev/mtd\$n > mtd\$n.bin; done
	tar -cf - *.bin; cd /; rm -rf \$d" | tar -xf - -C "$OUT"
while read -r n size name; do
	[ ! -f "$OUT/mtd$n.bin" ] || mv "$OUT/mtd$n.bin" "$OUT/$(file "$n" "$name")"
done <<<"$parts"

echo "== verifying against the router"
# SHA256SUMS only once verified: flash.sh takes its presence as a good backup
(cd "$OUT" && sha256sum ./*.bin | sed 's| \./| |' > SHA256SUMS.partial)
# The boot partitions and 0:ART must match. The large UBI partition is live
# (the overlay can write to it during the backup), so a change there is only
# reported.
bad=0 live=""
while read -r n size name; do
	want=$(awk -v n="$n" '$1 == n { print $2 }' <<<"$remote")
	got=$(awk -v f="$(file "$n" "$name")" '$2 == f { print $1 }' "$OUT/SHA256SUMS.partial")
	[ "$want" = "$got" ] && continue
	case " $big" in
	*" $n "*) live+="mtd$n ($name) " ;;
	*) echo "MISMATCH mtd$n ($name)"; bad=1 ;;
	esac
done <<<"$parts"
[ "$bad" = 0 ] || die "the backup in $OUT does not match the router; run it again"
mv "$OUT/SHA256SUMS.partial" "$OUT/SHA256SUMS"
[ -z "$live" ] || echo "note: $live changed while being read (live UBI); the boot partitions and 0:ART match"

ls -l "$OUT"
echo "DONE: $OUT ($(grep -c . <<<"$parts") partitions)."
echo "Copy it somewhere safe as well: 0:ART exists nowhere else."
