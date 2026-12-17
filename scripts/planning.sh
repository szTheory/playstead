#!/bin/sh
# Private OpenGSD planning checkout at .planning/. The public build never calls this.
#
#   planning.sh mount          clone the private repo into .planning/
#   planning.sh save [msg]     commit planning changes locally
#   planning.sh sync [msg]     commit, then push (verifies the repo is private first)
#   planning.sh status
set -eu

cd "$(git rev-parse --show-toplevel)"
repo=szTheory/playstead-planning
url=https://github.com/$repo.git

die() {
  printf 'planning: %s\n' "$*" >&2
  exit 1
}

planning_git() {
  git -C .planning "$@"
}

require_private() {
  visibility=$(gh api "repos/$repo" --jq '.visibility') ||
    die 'GitHub repository visibility could not be verified'
  [ "$visibility" = private ] || die "$repo is not private; refusing to push"
}

require_checkout() {
  [ -d .planning/.git ] || die 'no private checkout; run sh scripts/planning.sh mount'
  [ "$(planning_git remote get-url --push --all origin)" = "$url" ] ||
    die "the .planning origin is not $url"
  [ "$(planning_git symbolic-ref -q HEAD)" = refs/heads/main ] ||
    die 'switch the planning checkout to main first'
}

# GitHub rejects files over 100 MB. Keep such files on disk and commit a gzip copy.
compress_large() {
  find .planning -path .planning/.git -prune -o -type f -size +95M ! -name '*.gz' -print |
    while IFS= read -r file; do
      rel=${file#.planning/}
      if [ ! -f "$file.gz" ] || [ "$file" -nt "$file.gz" ]; then
        gzip -9 -n -c "$file" >"$file.gz"
      fi
      grep -qxF "/$rel" .planning/.gitignore 2>/dev/null ||
        printf '/%s\n' "$rel" >>.planning/.gitignore
    done
}

restore_large() {
  sed -n 's|^/\(.*\)|\1|p' .planning/.gitignore 2>/dev/null |
    while IFS= read -r rel; do
      file=.planning/$rel
      if [ ! -f "$file" ] && [ -f "$file.gz" ]; then
        gzip -d -c "$file.gz" >"$file"
      fi
    done
}

action=${1:-}
case $action in
  mount)
    if [ -e .planning ]; then
      require_checkout
    else
      require_private
      git clone --branch main -- "$url" .planning
    fi
    restore_large
    ;;
  save | sync)
    require_checkout
    compress_large
    planning_git add -A -- .
    if planning_git diff --cached --quiet; then
      printf 'planning: no new changes to commit\n'
    else
      planning_git commit -q -m "${2:-docs: update planning}"
      printf 'planning: committed %s\n' "$(planning_git rev-parse --short HEAD)"
    fi
    if [ "$action" = sync ]; then
      require_private
      planning_git push -q origin HEAD:refs/heads/main
      printf 'planning: pushed to %s\n' "$repo"
    fi
    ;;
  status)
    require_checkout
    planning_git status --short --branch
    ;;
  *) die 'usage: planning.sh mount | save [message] | sync [message] | status' ;;
esac
