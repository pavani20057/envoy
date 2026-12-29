Commit Message: Rust SDK: report an empty metadata namespace as an empty result instead of None

Additional Description:

Vulnerability class: correctness bug at the dynamic-module FFI seam that
makes a "found but empty" namespace indistinguishable from "not found" —
the same fail-closed correctness family as the earlier shared-reference and
fail-closed fixes accepted in this area.

The bug

`EnvoyHttpFilterImpl::get_metadata_keys` documents: "Returns a vector of
EnvoyBuffer representing the key names, or None if the namespace is not
found." But the implementation returns `None` whenever the count callback
reports 0 — which is also exactly what an existing but empty namespace
reports. A module cannot distinguish "namespace missing" from "namespace
present with zero keys". The two-phase count/fill contract of the ABI
already distinguishes the two (the fill callback fails only when the
namespace does not exist), but the `count == 0` early return discards that
information.

The sibling list getters (`get_upstream_hosts_attempted`, `get_ssl_uri_sans`,
...) return an empty vector for a zero count, which matches the documented
contract; the metadata-keys getter is the odd one out.

The fix

Drop the `count == 0` early return and let the fill callback decide: for a
missing namespace it returns false (`None`), for an existing-but-empty
namespace it returns true after writing zero entries (`Some(vec![])`). With
zero keys Envoy writes nothing into the zero-capacity storage, so the
pointer is never dereferenced.

Patch Rewards mapping

- Target: `source/extensions/dynamic_modules/sdk/rust/` — the Rust dynamic
  modules SDK, a qualifying Patch Rewards area.
- Class: correctness / fail-closed behavior at the FFI seam.
- Not a DoS fix: no hang/quadratic/resource-exhaustion behavior is involved.

Testing

- Behavior for `count > 0` is unchanged; the integration tests in
  `test/extensions/dynamic_modules/` cover the existing flows. A follow-up
  test asserting `Some(vec![])` for an empty namespace and `None` for a
  missing one belongs with the ABI tests.

Signed-off-by: pavani20057 <337717742+pavani20057@users.noreply.github.com>
