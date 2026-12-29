# Envoy Patch Rewards — Phase 2: Vulnerability-Fix PR Package

Three real, non-DoS vulnerability fixes for Envoy's dynamic-modules SDK (a
qualifying Patch Rewards area), produced from a full review of the Rust SDK
and the C++ HTTP-filter ABI implementation.

**No DoS fixes are included**: nothing here addresses hangs, quadratic scans
or resource exhaustion; every fix removes undefined behavior, a use-after-free
window, or a correctness gap. Every fix is behavior-preserving on the happy
path.

Base revision: `envoyproxy/envoy` `66f759bb083321b51631ba013822462a462fb602`
(default branch at review time). Patches apply with `git apply` against
anything close to that revision.

## The three fix PRs

| # | PR | File | Class | Diff |
|---|----|------|-------|------|
| 1 | Fail closed on null module buffers crossing the FFI seam | `source/extensions/filters/http/dynamic_modules/abi_impl.cc` | Memory safety (UB on `(nullptr, n)` string views; reachable via the Rust SDK's `send_response(.., None, None)`) | +127 / −104, 61 hunks |
| 2 | Make `EnvoyChildSpan` methods no-ops after `finish` | `source/extensions/dynamic_modules/sdk/rust/src/http.rs` | Use-after-free hardening (post-`finish` calls into a deleted C++ span) | +25, 8 hunks |
| 3 | Report an empty metadata namespace as an empty result | `source/extensions/dynamic_modules/sdk/rust/src/http.rs` | Correctness (found-but-empty indistinguishable from not-found) | +4 / −3, 1 hunk |

Each directory holds `PR_DESCRIPTION.md` (Commit Message + Additional
Description in Envoy's PR format, with the Patch Rewards mapping and the
no-DoS statement) and `fix.patch` (apply with `git apply`).

## How to turn each patch into a real pull request

Run `apply.sh` from a clone of your fork (requires `gh` authenticated), or
manually per fix:

```bash
git checkout -b patch-rewards/child-span-post-finish-uaf origin/main
git apply pr2_child_span_post_finish_uaf/fix.patch
git add -A
git commit -F pr2_child_span_post_finish_uaf/PR_DESCRIPTION.md
git push origin patch-rewards/child-span-post-finish-uaf
gh pr create --repo envoyproxy/envoy --base main \
  --head <you>:patch-rewards/child-span-post-finish-uaf \
  --title "Rust SDK: make EnvoyChildSpan calls no-ops after finish to prevent use-after-free" \
  --body-file pr2_child_span_post_finish_uaf/PR_DESCRIPTION.md
```

PRs 2 and 3 both touch `http.rs`; apply/merge PR 2 first and rebase PR 3 on
top (their hunks do not overlap, so the rebase is trivial).

## Verification performed

- All three patches were verified with `git apply --check` against the exact
  base revision, with repo-relative paths.
- Brace/paren balance and residual-scan checks on every patched file
  (no raw `(nullptr, len)` string-view constructions remain outside guarded
  paths).
- Happy-path behavior is unchanged by design; the existing
  `test/extensions/dynamic_modules/` suites cover the unchanged flows.
