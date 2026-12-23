#!/usr/bin/env bash
# Print the CHANGELOG.md entry for the next GL-BE3600 release: what changed on
# the port and upstream since the last release tag (be3600-<version>).
#
#   scripts/gl-be3600/release-notes.sh [-u UPSTREAM_REF] VERSION
#
#   -u UPSTREAM_REF  upstream branch the port sits on
#                    (default: upstream/flint3-be9300)
#
# The port is rebased onto upstream, so release tags are usually not
# ancestors of HEAD: port commits are matched by patch id (git cherry), and
# upstream progress is measured between the merge bases with UPSTREAM_REF.
# Release commits ("release: ...") are left out. Exits 3, printing nothing,
# when there is nothing new since the last release.
set -euo pipefail

UP=upstream/flint3-be9300
while getopts "u:h" o; do
	case $o in u) UP=$OPTARG ;; *) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
done
shift $((OPTIND - 1))
[ $# = 1 ] || { echo "usage: $0 [-u UPSTREAM_REF] VERSION" >&2; exit 1; }
VERSION=$1

UP_URL=https://github.com/perceival/openwrt-flint3
REPO_URL=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-SkeLLLa/openwrt-gl-be3600}

base=$(git merge-base HEAD "$UP")
prev=$(git tag -l 'be3600-[0-9]*' --sort=-v:refname | head -n1)
subjects() { grep -v '^[0-9a-f]* release: ' || true; }
item() { while read -r sha subject; do echo "- $subject (${sha:0:10})"; done; }

if [ -n "$prev" ]; then
	prev_base=$(git merge-base "$prev" "$UP")
	# + : commits on the port with no equivalent patch in the previous release
	port=$(git cherry -v "$prev" HEAD "$base" | sed -n 's/^+ //p' | subjects)
	upstream=$(git log --reverse --format='%H %s' "$prev_base..$base")
else
	prev_base=""
	port=$(git log --reverse --format='%H %s' "$base..HEAD" | subjects)
	upstream=""
fi
[ -n "$port" ] || [ -n "$upstream" ] || exit 3

echo "## be3600-$VERSION"
echo
echo "Upstream: [perceival/openwrt-flint3@${base:0:10}]($UP_URL/commit/$base)."
[ -n "$prev" ] && echo "Previous release: [$prev]($REPO_URL/releases/tag/$prev)."
echo
if [ -n "$port" ]; then
	echo "### GL-BE3600"
	echo
	item <<<"$port"
	echo
fi
if [ -n "$upstream" ]; then
	n=$(grep -c . <<<"$upstream")
	echo "### Upstream ($n commits, [compare]($UP_URL/compare/${prev_base:0:12}...${base:0:12}))"
	echo
	head -n 50 <<<"$upstream" | item
	[ "$n" -le 50 ] || echo "- … and $((n - 50)) more"
	echo
fi
