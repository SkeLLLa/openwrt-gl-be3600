#!/usr/bin/env bash
# Build GL-BE3600 images from a profile in configs/, optionally customised by a
# site directory (extra packages, extra feeds, first-boot settings, files).
#
#   scripts/gl-be3600/build.sh [options]
#
#   -p PROFILE   configs/PROFILE.config to start from (default: be3600)
#   -s SITE      site: a name under sites/ or a directory (default: none);
#                see sites/README.md
#   -o OUT       output directory (default: ./out)
#   -j JOBS      parallel make jobs (default: nproc)
#   -V VERSION   firmware version (default: today's date, YYYYMMDD); shown in
#                /etc/openwrt_release, the banner and LuCI, and in the image
#                file names
#   -n           native build: no container (host needs the build deps)
#   -C           compile through ccache (cache in .ccache/), so rebuilds after
#                a clean tree or a profile switch are mostly cache hits
#   -c           only resolve the configuration (feeds + .config), no build
#   -m           open make menuconfig on the resolved configuration and save
#                the package changes to SITE/packages.config (needs -s)
#   -h           help
#
# By default the build runs in a container (podman, else docker) built from
# scripts/gl-be3600/Containerfile. Images land in OUT/<name>-<version>/ with
# sha256sums, the manifest and the resolved configuration.
set -euo pipefail

TOP=$(cd "$(dirname "$0")/../.." && pwd)
PROFILE=be3600 SITE="" OUT="$TOP/out" JOBS=$(nproc) NATIVE=0 CONFIG_ONLY=0 MENU=0 CCACHE=0 VERSION=$(date +%Y%m%d)

usage() { sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
while getopts "p:s:o:j:V:nCcmh" o; do
	case $o in
	p) PROFILE=$OPTARG ;; s) SITE=$OPTARG ;; o) OUT=$OPTARG ;; j) JOBS=$OPTARG ;; V) VERSION=$OPTARG ;;
	n) NATIVE=1 ;; C) CCACHE=1 ;; c) CONFIG_ONLY=1 ;; m) MENU=1 CONFIG_ONLY=1 ;; h) usage ;; *) usage 1 ;;
	esac
done

die() { echo "build.sh: $*" >&2; exit 1; }
[[ "$VERSION" =~ ^[0-9A-Za-z][0-9A-Za-z.+~]*$ ]] || die "bad version '$VERSION' (letters, digits and . + ~)"
[ -f "$TOP/configs/$PROFILE.config" ] || die "no profile configs/$PROFILE.config ($(cd "$TOP/configs" && ls *.config | sed 's/\.config$//' | tr '\n' ' '))"
if [ -n "$SITE" ]; then
	[ ! -d "$SITE" ] && [ -d "$TOP/sites/$SITE" ] && SITE="$TOP/sites/$SITE"
	[ -d "$SITE" ] || die "site $SITE not found (neither a directory nor sites/$SITE)"
	SITE=$(cd "$SITE" && pwd)
fi
[ "$MENU" = 0 ] || [ -n "$SITE" ] || die "-m needs a site (-s) to save the package changes to"
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)

# ---------------------------------------------------------------- container
if [ "$NATIVE" = 0 ]; then
	ENGINE=$(command -v podman || command -v docker || true)
	[ -n "$ENGINE" ] || die "neither podman nor docker found (use -n for a native build)"
	IMAGE=openwrt-gl-be3600-build:24.04
	"$ENGINE" image exists "$IMAGE" 2>/dev/null || "$ENGINE" image inspect "$IMAGE" >/dev/null 2>&1 ||
		"$ENGINE" build -t "$IMAGE" -f "$TOP/scripts/gl-be3600/Containerfile" "$TOP/scripts/gl-be3600"
	user=(--user "$(id -u):$(id -g)")
	case "$ENGINE" in *podman) user=(--userns=keep-id) ;; esac
	mounts=(-v "$TOP:/src:Z" -v "$OUT:/out:Z")
	# A git worktree keeps its repository outside the tree; scripts/getver.sh
	# needs it for the revision (else versions end in "~unknown", which apk
	# rejects). Mount it at the same path, read-only; SELinux labelling is
	# disabled rather than relabelling the main checkout's .git.
	gitdir=$(git -C "$TOP" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
	case "$gitdir" in
	"" | "$TOP"/*) ;;
	*) mounts+=(-v "$gitdir:$gitdir:ro" --security-opt label=disable) ;;
	esac
	args=(-p "$PROFILE" -o /out -j "$JOBS" -V "$VERSION" -n)
	[ "$CCACHE" = 1 ] && args+=(-C)
	site_mode=ro; tty=()
	[ "$MENU" = 1 ] && { site_mode=rw; tty=(-it); args+=(-m); }
	[ -n "$SITE" ] && { mounts+=(-v "$SITE:/site:$site_mode,Z"); args+=(-s /site); }
	[ "$CONFIG_ONLY" = 1 ] && [ "$MENU" = 0 ] && args+=(-c)
	exec "$ENGINE" run --rm "${tty[@]}" "${user[@]}" -e HOME=/tmp -e TERM="${TERM:-xterm}" "${mounts[@]}" -w /src "$IMAGE" \
		scripts/gl-be3600/build.sh "${args[@]}"
fi

# ---------------------------------------------------------------- native build
cd "$TOP"
site_conf() { [ -n "$SITE" ] && [ -f "$SITE/site.conf" ] && (. "$SITE/site.conf"; eval "echo \"\${$1:-}\"") || true; }
NAME=$PROFILE
[ -n "$SITE" ] && NAME="$PROFILE-$(site_conf SITE_NAME)" && [ "$NAME" = "$PROFILE-" ] && NAME="$PROFILE-$(basename "$SITE")"

echo "== feeds"
if [ -n "$SITE" ] && [ -f "$SITE/feeds.conf" ]; then
	cat feeds.conf.default "$SITE/feeds.conf" > feeds.conf
else
	rm -f feeds.conf
fi
./scripts/feeds update -a >/tmp/feeds-update.log 2>&1 || { tail -20 /tmp/feeds-update.log; die "feeds update failed"; }
./scripts/feeds install -a >/tmp/feeds-install.log 2>&1 || { tail -20 /tmp/feeds-install.log; die "feeds install failed"; }

echo "== configuration ($NAME $VERSION)"
cp "configs/$PROFILE.config" .config
[ -n "$SITE" ] && [ -f "$SITE/packages.config" ] && cat "$SITE/packages.config" >> .config
# Version: VERSION_NUMBER replaces SNAPSHOT in the image and leads the file
# names (openwrt-VERSION-NAME-...); the revision stays as the version code
# but out of the file names. The package repository is unchanged.
cat >> .config <<EOF
CONFIG_IMAGEOPT=y
CONFIG_VERSIONOPT=y
CONFIG_VERSION_NUMBER="$VERSION"
CONFIG_VERSION_FILENAMES=y
# CONFIG_VERSION_CODE_FILENAMES is not set
EOF
if [ "$CCACHE" = 1 ]; then
	printf 'CONFIG_DEVEL=y\nCONFIG_CCACHE=y\n' >> .config
	# Identify a compiler by its version and configuration, not its mtime
	# (ccache's default): a fresh tree rebuilds the same cross compiler with a
	# new mtime, which would turn every target compile into a miss.
	export CCACHE_COMPILERCHECK='%compiler% -v'
fi
make defconfig >/dev/null
# make defconfig silently drops what it cannot satisfy: fail loudly instead.
# Packages the site switches off ("# CONFIG_PACKAGE_x is not set") are meant
# to be missing.
off=$( { [ -n "$SITE" ] && cat "$SITE/packages.config" 2>/dev/null; } |
	sed -n 's/^# \(CONFIG_PACKAGE_[^ ]*\) is not set$/\1/p' || true)
missing=$(cat "configs/$PROFILE.config" ${SITE:+"$SITE/packages.config"} 2>/dev/null |
	sed -n 's/^\(CONFIG_PACKAGE_[^=]*\)=y$/\1/p' | sort -u |
	while read -r sym; do
		grep -qx "$sym=y" .config || grep -qx "$sym" <<<"$off" || echo "${sym#CONFIG_PACKAGE_}"
	done)
[ -z "$missing" ] || die "packages dropped by make defconfig (missing feed or conflict): $missing"

# Site files: site/files plus first-boot settings generated from site.conf,
# overlaid after the tree's files/ (see SITE_FILES in include/rootfs.mk).
SITE_FILES=""
if [ -n "$SITE" ]; then
	SITE_FILES="$TOP/build_dir/site-files"
	rm -rf "$SITE_FILES"; mkdir -p "$SITE_FILES"
	[ -d "$SITE/files" ] && cp -a "$SITE/files/." "$SITE_FILES/"
	scripts/gl-be3600/site-defaults.sh "$SITE" "$SITE_FILES"
fi

if [ "$MENU" = 1 ]; then
	cp .config /tmp/config.before
	make menuconfig
	make defconfig >/dev/null
	# Packages switched on or off relative to profile + site, as site lines.
	pk() { sed -n 's/^CONFIG_PACKAGE_\([^=]*\)=y$/\1/p' "$1" | sort; }
	added=$(comm -13 <(pk /tmp/config.before) <(pk .config))
	removed=$(comm -23 <(pk /tmp/config.before) <(pk .config))
	if [ -z "$added$removed" ]; then
		echo "menuconfig: no package changes"
	else
		{
			echo "# from make menuconfig, $(date +%F)"
			for p in $added; do echo "CONFIG_PACKAGE_$p=y"; done
			for p in $removed; do echo "# CONFIG_PACKAGE_$p is not set"; done
		} >> "$SITE/packages.config"
		echo "menuconfig: $(echo "$added" | grep -c . || true) added, $(echo "$removed" | grep -c . || true) removed -> packages.config"
	fi
	exit 0
fi
[ "$CONFIG_ONLY" = 1 ] && { echo "configuration resolved (.config)"; exit 0; }

echo "== download"
make -j"$JOBS" download >/tmp/download.log 2>&1 || { tail -20 /tmp/download.log; die "download failed"; }
echo "== build (log: build.log)"
make -j"$JOBS" EXTRA_IMAGE_NAME="$NAME" SITE_FILES="$SITE_FILES" >build.log 2>&1 ||
	{ grep -nE "ERROR|Error [0-9]" build.log | tail -15; die "build failed, see build.log (or rerun with -j1 V=s)"; }

dest="$OUT/$NAME-$VERSION"
mkdir -p "$dest"
bin=bin/targets/qualcommbe/ipq53xx
img="$bin/openwrt-$(echo "$VERSION-$NAME" | tr 'A-Z_' 'a-z-')-qualcommbe-ipq53xx"
cp "$img"-*-squashfs-factory.bin "$img"-*-squashfs-sysupgrade.bin "$img"-*.manifest "$dest/"
./scripts/diffconfig.sh > "$dest/$NAME.diffconfig"
(cd "$dest" && sha256sum ./*.bin ./*.manifest | sed 's| \./| |' > sha256sums)
echo "== done: $dest"
ls -l "$dest"
