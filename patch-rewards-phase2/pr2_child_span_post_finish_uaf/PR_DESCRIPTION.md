Commit Message: Rust SDK: make EnvoyChildSpan calls no-ops after finish to prevent use-after-free

Additional Description:

Vulnerability class: use-after-free on the dynamic-module FFI seam after
`EnvoyChildSpan::finish`.

The bug

`envoy_dynamic_module_callback_http_child_span_finish` finishes and deletes
the C++ `Tracing::Span`:

```cpp
  auto* span = static_cast<Tracing::Span*>(span_ptr);
  span->finishSpan();
  delete span;
```

On the Rust side, only `finish()` checks the `finished` flag.
`EnvoyChildSpanImpl`'s other methods (`set_tag`, `set_tags`, `set_operation`,
`log`, `set_sampled`, `set_baggage`, `spawn_child`) take `&self` and make no
check, so they call the ABI functions with the now-dangling `raw_ptr`.
Because `finish` takes `&mut self` while the others take `&self`, nothing in
the type system prevents a module from holding a shared reference across
`finish` and calling a tag/log method afterwards — for example finishing a
child span in one hook and logging on it from a later hook through a `&self`
borrow. The result is a call into freed Envoy memory.

This is exactly the seam hazard the SDK already treats as "a contract
violation must not be undefined behavior": `ffi_helpers.rs` documents the
same philosophy for `(nullptr, len)` slices ("a caller-side contract
violation; this function logs an error and still returns an empty slice
rather than dereferencing").

The fix

Every `EnvoyChildSpanImpl` method returns early when `finished` is set, so
post-`finish` use becomes a no-op instead of an FFI call into the deleted
span. `finish` and `Drop` already guard double-finish and are unchanged. The
trait documentation for `finish` now states that all methods of a finished
span are no-ops.

Patch Rewards mapping

- Target: `source/extensions/dynamic_modules/sdk/rust/` — the Rust dynamic
  modules SDK, a qualifying Patch Rewards area.
- Class: memory-safety hardening at the FFI seam (defense-in-depth against
  use-after-free).
- Not a DoS fix: no hang/quadratic/resource-exhaustion behavior is involved.

Testing

- No behavior change on the happy path (`finished == false`), so the existing
  integration tests in `test/extensions/dynamic_modules/` cover the unchanged
  flow; the guard only short-circuits the post-finish misuse path, which
  cannot be exercised without calling into a deleted span.

Signed-off-by: pavani20057 <337717742+pavani20057@users.noreply.github.com>
