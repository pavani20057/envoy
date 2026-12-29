#!/usr/bin/env bash
# Turns each verified fix patch into a real code PR against envoyproxy/envoy.
# Run from a clone of YOUR fork of envoyproxy/envoy, with this package alongside it.
# Requires: git, gh (GitHub CLI) authenticated, DCO sign-off email configured.
set -euo pipefail

PKG="$(cd "$(dirname "$0")" && pwd)"
UPSTREAM="envoyproxy/envoy"
FORK="$(git config --get remote.origin.url | sed -E 's#.*github.com[:/]##; s#\.git$##')"

declare -a BRANCHES=(
  "patch-rewards/ffi-null-buffer-fail-closed"
  "patch-rewards/child-span-post-finish-uaf"
  "patch-rewards/metadata-keys-empty-vs-missing"
)
declare -a DIRS=(
  "pr1_null_buffer_fail_closed"
  "pr2_child_span_post_finish_uaf"
  "pr3_metadata_keys_empty_vs_missing"
)
declare -a TITLES=(
  "dynamic modules: fail closed on null module buffers crossing the FFI seam"
  "Rust SDK: make EnvoyChildSpan calls no-ops after finish to prevent use-after-free"
  "Rust SDK: report an empty metadata namespace as an empty result instead of None"
)

i=0
for dir in "${DIRS[@]}"; do
  branch="${BRANCHES[$i]}"
  git fetch origin main --quiet
  git checkout -B "$branch" origin/main
  REPO_ROOT="$(git rev-parse --show-toplevel)"
  # Patch paths are repo-relative; apply from the root.
  ( cd "$REPO_ROOT" && git apply --check "$PKG/$dir/fix.patch" && git apply "$PKG/$dir/fix.patch" )
  git add -A
  # PR_DESCRIPTION.md contains subject line, body and the DCO sign-off.
  git commit -F "$PKG/$dir/PR_DESCRIPTION.md"
  git push -u origin "$branch"
  gh pr create --repo "$UPSTREAM" --base main --head "$FORK:$branch" \
    --title "${TITLES[$i]}" --body-file "$PKG/$dir/PR_DESCRIPTION.md"
  i=$((i+1))
done

echo "All three PRs created."
