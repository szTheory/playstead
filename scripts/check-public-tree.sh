#!/bin/sh
# Keep private planning files and local machine paths out of this public repo.
#
#   check-public-tree.sh --index             check what is staged (pre-commit, CI)
#   check-public-tree.sh --history <oid>...  check commits not yet on origin (pre-push)
set -eu

cd "$(git rev-parse --show-toplevel)"

fail() {
  printf 'public-tree: %s\n' "$*" >&2
  exit 1
}

# Obviously synthetic home directories used by tests and CI runners.
allowed_homes='/Users/(runner|owner|private|example|alice)([^A-Za-z0-9._-]|$)'

check_index() {
  [ -z "$(git ls-files -- .planning)" ] ||
    fail '.planning/ is tracked. It belongs in the private repo: git rm -r --cached .planning'
  found=$(git grep --cached -n -I -E '/Users/[A-Za-z0-9._-]+' -- . | grep -v -E "$allowed_homes" || true)
  [ -z "$found" ] || fail "tracked files contain a real home path:
$found"
}

check_history() {
  for oid in "$@"; do
    bad=$(git log --format=%h --diff-filter=AMR "$oid" --not --remotes=origin -- .planning | head -5)
    [ -z "$bad" ] || fail "refusing to publish: unpushed commits add planning files, for example:
$bad
Rebuild the branch from origin/main without them."
  done
}

case ${1:-} in
  --index) check_index ;;
  --history)
    shift
    check_history "$@"
    ;;
  *) fail 'usage: check-public-tree.sh --index | --history <oid>...' ;;
esac
