#!/bin/sh
# Moves our commits onto upstream's newest master. Upstream rewrites its history
# with every Chromium version, so there is nothing to merge: our commits are
# picked onto the new master, and the old history is tied in as a second parent.
#   src/pangea/update.sh start     picks our commits onto upstream's master
#   (on a conflict: fix it, git add, git cherry-pick --continue)
#   src/pangea/update.sh finish    ties the old history in and notes the new base
set -eu
cd "$(git rev-parse --show-toplevel)"
state=$(git rev-parse --git-path pangea-update)

case "${1:-}" in
  start)
    [ -z "$(git status --porcelain)" ] || { echo "commit or stash first" >&2; exit 1; }
    old=$(git rev-parse HEAD)
    base=$(cat src/pangea/UPSTREAM)
    git fetch https://github.com/klzgrad/naiveproxy.git master
    new=$(git rev-parse FETCH_HEAD)
    [ "$new" != "$base" ] || { echo "already on upstream's newest master"; exit 0; }
    ours=$(git rev-list --first-parent --no-merges --reverse "$base..$old")
    printf '%s\n%s\n' "$old" "$new" >"$state"
    git checkout -b "upstream-$(printf %.12s "$new")" "$new"
    git cherry-pick $ours
    echo "Now compare BuildURLRequestContext and MySSLConfigService in"
    echo "src/net/tools/naive/naive_proxy_bin.cc with src/pangea/capi, commit what"
    echo "has to change, and run: src/pangea/update.sh finish"
    ;;
  finish)
    old=$(sed -n 1p "$state")
    new=$(sed -n 2p "$state")
    git merge -s ours --no-commit --allow-unrelated-histories "$old"
    echo "$new" >src/pangea/UPSTREAM
    git add src/pangea/UPSTREAM
    git commit -m "Move to upstream $(printf %.12s "$new"), Chromium $(cat CHROMIUM_VERSION)"
    rm -f "$state"
    ;;
  *)
    sed -n '2,8s/^# \{0,1\}//p' "$0"
    exit 1
    ;;
esac
