#!/usr/bin/env bash
# Interactive set-up of a custom GL-BE3600 build: asks for a profile, package
# groups, individual packages and the basic first-boot settings, writes them
# as a site under sites/<name>/ (ignored by git) and offers to build it.
#
#   scripts/gl-be3600/configure.sh [NAME]
#
# Package groups come from scripts/gl-be3600/package-groups. Individual
# packages are searched in the package index (tmp/.packageinfo), which the
# script can create first (a configuration-only build.sh run). For full
# control it can open make menuconfig (build.sh -m).
#
# Everything the site holds ends up in the image in clear text, including
# a Wi-Fi key or root password hash entered here.
set -euo pipefail

TOP=$(cd "$(dirname "$0")/../.." && pwd)
cd "$TOP"
BUILD=scripts/gl-be3600/build.sh
GROUPS_FILE=scripts/gl-be3600/package-groups
INDEX=tmp/.packageinfo

die() { echo "configure.sh: $*" >&2; exit 1; }
[ -t 0 ] && [ -t 1 ] || die "needs an interactive terminal"
case "${1:-}" in -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac

b=$(tput bold 2>/dev/null || true) n=$(tput sgr0 2>/dev/null || true)
title() { printf '\n%s== %s%s\n' "$b" "$1" "$n"; }
# ask PROMPT [DEFAULT] -> answer on stdout
ask() { local a; read -r -p "$1${2:+ [$2]}: " a; printf '%s' "${a:-${2:-}}"; }
# confirm PROMPT DEFAULT(y|n)
confirm() {
	local a d=$2; read -r -p "$1 [$([ "$d" = y ] && echo Y/n || echo y/N)]: " a
	a=${a:-$d}; [ "$a" = y ] || [ "$a" = Y ]
}
# Single-quote a value for site.conf.
q() { printf "'%s'" "$(printf %s "$1" | sed "s/'/'\\\\''/g")"; }

# ------------------------------------------------------------------ site name
title "Site"
echo "The site is saved as sites/<name>/ (ignored by git); the image name"
echo "becomes openwrt-<profile>-<name>-..."
while :; do
	NAME=${1:-$(ask "Site name" home)}; set --
	[[ "$NAME" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo "  lower-case letters, digits, - and _ only"; continue; }
	[[ "$NAME" == example-* ]] && { echo "  example-* names are reserved for the tracked examples"; continue; }
	break
done
DIR=sites/$NAME
if [ -e "$DIR" ]; then
	confirm "$DIR exists. Replace it (the old one is kept as $DIR.bak-<time>)?" n || die "keeping $DIR; pick another name"
	mv "$DIR" "$DIR.bak-$(date +%Y%m%d-%H%M%S)"
fi

# ------------------------------------------------------------------ profile
title "Profile"
mapfile -t PROFILES < <(cd configs && ls be3600*.config | sed 's/\.config$//' | grep -v -- -debug)
for i in "${!PROFILES[@]}"; do
	desc=$(sed -n '1s/^# *//p' "configs/${PROFILES[$i]}.config" | cut -c1-70)
	printf '  %d) %-15s %s\n' "$((i + 1))" "${PROFILES[$i]}" "$desc"
done
def=1; for i in "${!PROFILES[@]}"; do [ "${PROFILES[$i]}" = be3600-router ] && def=$((i + 1)); done
while :; do
	k=$(ask "Profile" "$def")
	[[ "$k" =~ ^[0-9]+$ ]] && [ "$k" -ge 1 ] && [ "$k" -le "${#PROFILES[@]}" ] && break
done
PROFILE=${PROFILES[$((k - 1))]}
PCONF=configs/$PROFILE.config
in_profile() { grep -qx "CONFIG_PACKAGE_$1=y" "$PCONF"; }

# ------------------------------------------------------------------ groups
G_ID=() G_TITLE=() G_PKGS=() G_FEED=() G_IN=() G_SEL=()
trim() { local v=$1; v=${v#"${v%%[![:space:]]*}"}; printf '%s' "${v%"${v##*[![:space:]]}"}"; }
while IFS='|' read -r id t p f; do
	id=$(trim "$id"); [ -z "$id" ] || [[ "$id" == \#* ]] && continue
	p=$(trim "$p"); all=1
	for x in $p; do [[ "$x" == -* ]] && continue; in_profile "$x" || { all=0; break; }; done
	G_ID+=("$id") G_TITLE+=("$(trim "$t")") G_PKGS+=("$p") G_FEED+=("$(trim "${f:-}")")
	G_IN+=("$all") G_SEL+=(0)
done < "$GROUPS_FILE"

title "Package groups for $PROFILE"
echo "Type the numbers to toggle (e.g. 1 5 12), Enter when done."
echo "[=] is already in the profile; to remove profile packages use menuconfig later."
while :; do
	echo
	for i in "${!G_ID[@]}"; do
		if [ "${G_IN[$i]}" = 1 ]; then m="="; elif [ "${G_SEL[$i]}" = 1 ]; then m="x"; else m=" "; fi
		printf '  [%s] %2d %s\n' "$m" "$((i + 1))" "${G_TITLE[$i]}"
	done
	a=$(ask "Toggle")
	[ -z "$a" ] && break
	for k in $a; do
		[[ "$k" =~ ^[0-9]+$ ]] && [ "$k" -ge 1 ] && [ "$k" -le "${#G_ID[@]}" ] || { echo "  ignoring '$k'"; continue; }
		i=$((k - 1)); [ "${G_IN[$i]}" = 1 ] && { echo "  ${G_TITLE[$i]} is in the profile already"; continue; }
		G_SEL[$i]=$((1 - G_SEL[$i]))
	done
done

# ------------------------------------------------------------------ single packages
EXTRA=()
title "Individual packages"
if [ ! -s "$INDEX" ]; then
	echo "The package index ($INDEX) is created by a configuration-only build"
	echo "(feeds update + defconfig; a few minutes the first time)."
	confirm "Create it now?" y && "$BUILD" -c -p "$PROFILE" | tail -n 1
fi
if [ -s "$INDEX" ]; then
	echo "Search by name or description; Enter on an empty search to finish."
	while :; do
		term=$(ask "Search")
		[ -z "$term" ] && break
		mapfile -t hits < <(awk -v t="$term" '
			/^Package: /{p=$2} /^Title: /{ti=substr($0,8); if (index(tolower(p" "ti), tolower(t))) print p "\t" ti}' "$INDEX" |
			sort -u | head -n 40)
		[ "${#hits[@]}" -gt 0 ] || { echo "  nothing found"; continue; }
		for i in "${!hits[@]}"; do
			p=${hits[$i]%%$'\t'*}; mark=" "; in_profile "$p" && mark="="
			printf '  [%s] %2d %-32s %s\n' "$mark" "$((i + 1))" "$p" "${hits[$i]#*$'\t'}" | cut -c1-110
		done
		[ "${#hits[@]}" -lt 40 ] || echo "  (first 40 shown; refine the search)"
		for k in $(ask "Add numbers"); do
			[[ "$k" =~ ^[0-9]+$ ]] && [ "$k" -ge 1 ] && [ "$k" -le "${#hits[@]}" ] || continue
			p=${hits[$((k - 1))]%%$'\t'*}; EXTRA+=("$p"); echo "  + $p"
		done
	done
else
	echo "Skipped (no index). Add packages later in $DIR/packages.config."
fi

# ------------------------------------------------------------------ first-boot settings
title "First-boot settings"
HOSTNAME=$(ask "Hostname" "$NAME")
while :; do
	LAN=$(ask "LAN address/prefix" 192.168.1.1/24)
	[[ "$LAN" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$ ]] && break; echo "  e.g. 192.168.10.1/24"
done
hz=$(timedatectl show -p Timezone --value 2>/dev/null || readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||' || true)
ZONE=$(ask "Time zone" "${hz:-UTC}")
TZPOSIX=$(tail -n 1 "/usr/share/zoneinfo/$ZONE" 2>/dev/null | grep -v '^TZif' || true)
[ -n "$TZPOSIX" ] || TZPOSIX=$(ask "POSIX TZ string for $ZONE (e.g. CET-1CEST,M3.5.0,M10.5.0/3)" UTC0)
while :; do
	COUNTRY=$(ask "Wi-Fi country (2 letters; both radios)" DE | tr a-z A-Z)
	[[ "$COUNTRY" =~ ^[A-Z]{2}$ ]] && break
done
SSID=$(ask "Wi-Fi name (SSID) for both bands" "$HOSTNAME")
WIFI_KEY=""
if confirm "Set a Wi-Fi password now (stored in the image in clear text)?" n; then
	while :; do
		read -r -s -p "Wi-Fi password (8-63 characters): " WIFI_KEY; echo
		[ "${#WIFI_KEY}" -ge 8 ] && [ "${#WIFI_KEY}" -le 63 ] && break; echo "  8 to 63 characters"
	done
else
	echo "  radios stay off until a password is set on the router"
fi
KEYFILE=""
for k in ~/.ssh/id_ed25519.pub ~/.ssh/id_ecdsa.pub ~/.ssh/id_rsa.pub; do [ -f "$k" ] && { KEYFILE=$k; break; }; done
KEYFILE=$(ask "SSH public key file for root (empty: none)" "$KEYFILE")
[ -z "$KEYFILE" ] || [ -f "$KEYFILE" ] || die "$KEYFILE not found"
KEYONLY=0
[ -n "$KEYFILE" ] && confirm "Disable SSH password logins (key only)?" y && KEYONLY=1
ROOTHASH=""
if command -v openssl >/dev/null && confirm "Set the root password now (hash stored in the image)?" n; then
	while :; do
		read -r -s -p "Root password: " p1; echo; read -r -s -p "Again: " p2; echo
		[ -n "$p1" ] && [ "$p1" = "$p2" ] && break; echo "  empty or not matching"
	done
	ROOTHASH=$(printf '%s\n' "$p1" | openssl passwd -6 -stdin); unset p1 p2
fi

# ------------------------------------------------------------------ write the site
umask 077
mkdir -p "$DIR"
{
	echo "# Generated by scripts/gl-be3600/configure.sh on $(date +%F) for $PROFILE."
	echo "# Build: scripts/gl-be3600/build.sh -p $PROFILE -s $NAME"
	echo "# Everything here is baked into the image in clear text."
	echo "SITE_NAME=$NAME"
	echo "HOSTNAME=$(q "$HOSTNAME")"
	echo "ZONENAME=$(q "$ZONE")"
	echo "TIMEZONE=$(q "$TZPOSIX")"
	echo "LAN_IPADDR=$LAN"
	echo "LAN_DOMAIN=lan"
	echo "SSH_KEY_ONLY=$KEYONLY"
	[ -n "$ROOTHASH" ] && echo "ROOT_PASSWORD_HASH=$(q "$ROOTHASH")"
	echo "WIFI_COUNTRY=$COUNTRY"
	echo "WIFI_SSID_2G=$(q "$SSID")"
	echo "WIFI_SSID_5G=$(q "$SSID")"
	[ -n "$WIFI_KEY" ] && echo "WIFI_KEY=$(q "$WIFI_KEY")"
	true
} > "$DIR/site.conf"
unset WIFI_KEY ROOTHASH

{
	echo "# On top of $PROFILE; generated by configure.sh on $(date +%F)."
	for i in "${!G_ID[@]}"; do
		[ "${G_SEL[$i]}" = 1 ] || continue
		echo "# ${G_TITLE[$i]}"
		for x in ${G_PKGS[$i]}; do
			if [[ "$x" == -* ]]; then echo "# CONFIG_PACKAGE_${x#-} is not set"; else echo "CONFIG_PACKAGE_$x=y"; fi
		done
	done
	if [ "${#EXTRA[@]}" -gt 0 ]; then
		echo "# Individual packages"
		printf '%s\n' "${EXTRA[@]}" | sort -u | sed 's/^/CONFIG_PACKAGE_/; s/$/=y/'
	fi
} > "$DIR/packages.config"

: > "$DIR/feeds.conf"
for i in "${!G_ID[@]}"; do
	[ "${G_SEL[$i]}" = 1 ] && [ -n "${G_FEED[$i]}" ] && echo "${G_FEED[$i]}" >> "$DIR/feeds.conf"
done
sort -u -o "$DIR/feeds.conf" "$DIR/feeds.conf"
[ -s "$DIR/feeds.conf" ] || rm -f "$DIR/feeds.conf"
[ -z "$KEYFILE" ] || cp "$KEYFILE" "$DIR/authorized_keys"

title "Written $DIR"
ls -1 "$DIR" | sed 's/^/  /'

# ------------------------------------------------------------------ fine-tune, check, build
if confirm "Fine-tune packages in make menuconfig (full package list)?" n; then
	"$BUILD" -m -p "$PROFILE" -s "$NAME"
fi
title "Checking the configuration"
if ! "$BUILD" -c -p "$PROFILE" -s "$NAME" 2>&1 | grep -E "^build.sh:|configuration resolved"; then
	die "check failed: see the message above, fix $DIR/packages.config and rerun $BUILD -c -p $PROFILE -s $NAME"
fi
echo
echo "Build any time with:  $BUILD -p $PROFILE -s $NAME"
confirm "Build now?" y && exec "$BUILD" -p "$PROFILE" -s "$NAME"
exit 0
