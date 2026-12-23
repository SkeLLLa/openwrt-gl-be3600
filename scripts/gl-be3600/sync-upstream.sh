#!/usr/bin/env bash
# Bring master up to date with upstream and rebase the port onto it.
#
#   scripts/gl-be3600/sync-upstream.sh [-r]
#
#   (no option)  fetch upstream and fast-forward master (and the
#                flint3-be9300 mirror branch) to it
#   -r           also rebase be3600 onto the new master (needs a clean tree
#                with be3600 checked out)
#
# Upstream is perceival/openwrt-flint3, branch flint3-be9300; the remote is
# added as "upstream" if missing. Nothing is pushed: the script prints the
# push commands for the fork (be3600 needs --force-with-lease after a rebase).
# After a rebase, check the BE3600 ath12k patches still apply:
#   make package/kernel/mac80211/{clean,prepare} V=s
set -euo pipefail

URL=https://github.com/perceival/openwrt-flint3.git
UP_BRANCH=flint3-be9300
REBASE=0
while getopts "rh" o; do
	case $o in r) REBASE=1 ;; *) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
done

die() { echo "sync-upstream.sh: $*" >&2; exit 1; }
cd "$(git rev-parse --show-toplevel)"
git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "$URL"
git fetch upstream "$UP_BRANCH"
new=$(git rev-parse "upstream/$UP_BRANCH")

cur=$(git branch --show-current)
for b in master "$UP_BRANCH"; do
	if ! git rev-parse -q --verify "refs/heads/$b" >/dev/null; then
		git branch -q "$b" "$new" && echo "$b: created at ${new:0:10}"
		continue
	fi
	old=$(git rev-parse "$b")
	[ "$old" = "$new" ] && { echo "$b: up to date (${new:0:10})"; continue; }
	git merge-base --is-ancestor "$old" "$new" || die "$b has commits upstream lacks; not touching it"
	if [ "$b" = "$cur" ]; then git merge --ff-only -q "$new"; else git branch -f "$b" "$new"; fi
	echo "$b: ${old:0:10} -> ${new:0:10} ($(git rev-list --count "$old..$new") commits)"
done

if [ "$REBASE" = 1 ]; then
	[ "$cur" = be3600 ] || die "check out be3600 to rebase it"
	git diff --quiet && git diff --cached --quiet || die "the tree has uncommitted changes"
	# The port removes upstream's CI workflows; when upstream edits one, the
	# rebase stops on a modify/delete conflict: keep it removed and go on.
	ok=0
	git rebase master && ok=1
	while [ "$ok" = 0 ]; do
		c=$(git diff --name-only --diff-filter=U)
		[ -n "$c" ] && ! grep -qv '^\.github/workflows/' <<<"$c" && ! grep -q 'gl-be3600' <<<"$c" ||
			die "rebase stopped on a conflict: resolve, git rebase --continue, then rerun"
		echo "keeping upstream workflows removed: $(echo $c)"
		git rm -q --ignore-unmatch -- $c
		GIT_EDITOR=true git rebase --continue && ok=1
	done
	echo "be3600: rebased onto master ($(git rev-list --count master..be3600) commits on top)"
fi

origin=$(git remote get-url origin >/dev/null 2>&1 && echo origin || git remote | head -n1)
echo
echo "To publish:"
echo "  git push $origin master $UP_BRANCH"
[ "$REBASE" = 1 ] && echo "  git push --force-with-lease $origin be3600"
exit 0
