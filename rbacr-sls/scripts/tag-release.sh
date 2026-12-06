#!/usr/bin/env bash
# Tags the current commit, which must be on main, with the current version
# as a general-availability release, and pushes the tag, which starts the
# Release workflow (.github/workflows/release.yml) and Deploy
# (.github/workflows/deploy.yml, https://rbacr.nu01.com). Used by
# scripts/release-ga.sh: `bash scripts/tag-release.sh`.
#
# The tag is X.Y.Z-GA: X and Y from version.X.txt and version.Y.txt, Z
# the current time (see scripts/version.sh). The workflows build and deploy
# that same version. DRY_RUN=1 checks and prints the tag without creating it.
set -euo pipefail

if [[ $# -gt 0 ]]; then
  echo "usage: $0 (no arguments: GA is the only release kind)" >&2
  exit 2
fi

cd "$(dirname "$0")/.."
source scripts/version.sh
tag="$VERSION-GA"

if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  echo "error: uncommitted changes; commit and push them first" >&2
  exit 1
fi
git fetch --quiet origin
if [[ -z "$(git branch --remotes --contains HEAD)" ]]; then
  echo "error: $(git rev-parse --short HEAD) isn't pushed; push it first" >&2
  exit 1
fi
if ! git merge-base --is-ancestor HEAD origin/main; then
  echo "error: a GA release must be a commit on main (check out main and pull)" >&2
  exit 1
fi
if git rev-parse --quiet --verify "refs/tags/$tag" >/dev/null ||
  git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null; then
  echo "error: tag $tag already exists; try again in a minute" >&2
  exit 1
fi

echo "Tagging $(git rev-parse --short HEAD) as $tag"
if [[ "${DRY_RUN:-}" == 1 ]]; then
  echo "Dry run: not tagged."
  exit 0
fi
git tag --annotate "$tag" --message "rbacr $tag"
git push --quiet origin "refs/tags/$tag"
repo="$(git remote get-url origin | sed -e 's#^git@github.com:#https://github.com/#' -e 's#\.git$##')"
echo "Pushed $tag. The Release workflow publishes it as rbacr-$tag, and Deploy deploys it:"
echo "  $repo/actions/workflows/release.yml"
echo "  $repo/actions/workflows/deploy.yml"
