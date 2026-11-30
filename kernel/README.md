# kernel/

Code that belongs to Rinux's side of the kernel.

**Empty by design.** The kernel itself is not forked here yet: phase 2 vendors the base kernel
(Asterinas, MPL-2.0) by commit under `kernel/base/` and keeps our modifications as patches in
`patches/`. Nothing is copied in until the patch workflow is proven, because a fork you cannot
rebase is a fork you cannot maintain.

Rules that will apply to everything in this directory:

- Safe Rust only. If a change needs `unsafe`, it belongs in the base layer and must be justified.
- Every file states which upstream interface it implements, with a link to the source of truth.
- No patch without a test that fails before it and passes after it.
