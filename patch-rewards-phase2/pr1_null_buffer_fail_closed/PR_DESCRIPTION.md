Commit Message: dynamic modules: fail closed on null module buffers crossing the FFI seam

Additional Description:

Vulnerability class: undefined behavior at the dynamic-module FFI seam —
constructing `absl::string_view` (which is `std::string_view`) from a
`(nullptr, n)` module buffer.

The bug

Every dynamic-module SDK represents an "absent/empty" module buffer as
`(nullptr, 0)`:

- The Rust SDK builds exactly that whenever a module passes `None`. In
  `send_response`, `body_ptr`/`details_ptr` are
  `body.map(|s| s.as_ptr()).unwrap_or(std::ptr::null())`
  (source/extensions/dynamic_modules/sdk/rust/src/http.rs).
- The C++ and Go SDKs let modules construct the ABI structs directly, so a
  `(nullptr, len)` or `(nullptr, 0)` buffer is trivially expressible there.

On the Envoy side, most callbacks convert these buffers with raw
`absl::string_view{buf.ptr, buf.length}` constructions. Per
[string.view.cons], the two-argument constructor requires `[s, s + n)` to be
a valid range, so a null pointer is undefined behavior even for `n == 0`;
hardened builds (libc++ `_LIBCPP_HARDENING_MODE`, libstdc++
`_GLIBCXX_ASSERTIONS`) turn it into an abort. The newest callbacks already
acknowledge this hazard and route through the null-tolerant helper
`moduleBufferToStringView` ("tolerating the null buffer that a module passes
to mean 'absent' rather than constructing a string view from a null
pointer"), but the older callbacks never adopted it.

Reachable today: a Rust module calling `send_response(200, &[], None, None)`
passes `(nullptr, 0)` for both `body` and `details`, and
`envoy_dynamic_module_callback_http_send_response` constructs two null
string views from them. The same raw pattern exists for module-provided
keys and values in the header setters/getters, the metadata setters, the
filter-state setters, the callout/stream header loops and the tracing
setters.

The fix

Route every module-owned buffer through the existing
`moduleBufferToStringView` helper at the ABI boundary (the helper is moved
above its earliest new user), and make the callout-body guard keep the body
add and the `content-length` consistent for a `(nullptr, len > 0)` buffer.
Behavior for well-formed `(ptr, len)` buffers is unchanged. A
`(nullptr, len)` buffer now fails closed (treated as empty/absent) instead
of being undefined behavior.

Patch Rewards mapping

- Target: `source/extensions/filters/http/dynamic_modules/` — the C++ side of
  the dynamic modules SDK, a qualifying Patch Rewards area.
- Class: memory safety / fail-closed hardening (no behavior change on the
  happy path).
- Not a DoS fix: nothing here addresses hangs, quadratic scans or resource
  exhaustion; this removes UB on the FFI seam.

Testing

- Existing `test/extensions/dynamic_modules/abi_impl_test.cc` coverage passes
  unchanged (happy-path behavior is identical).
- The null-buffer paths are exercised by modules built from the C++/Go SDKs,
  which can pass `(nullptr, 0)`; the Rust SDK reaches it via
  `send_response(..., None, None)`.

Signed-off-by: pavani20057 <337717742+pavani20057@users.noreply.github.com>
