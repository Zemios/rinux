`match_and_call` derives the component key by cutting the registry path at the **first**
occurrence of `src/`:

```rust
str.trim_end_matches(str.get(str.find("src/").unwrap()..str.len()).unwrap())
```

If the repository is checked out under a directory that itself contains `src/` — for example
`$HOME/src/asterinas` — the first occurrence belongs to the home directory, the key becomes
`/home/<user>`, and every component lookup fails with
`NotIncludeAllComponent("/home/<user>")`. The kernel panics right after
`OSTD initialized. Preparing components.`

Switching to `rfind` fixes this while preserving the existing behaviour for paths without an
earlier `src/` (and the `tests/` case is handled the same way).

Reproduction: clone into `~/src/asterinas`, build and boot. Without the patch the kernel panics;
with it, the same checkout boots normally (A/B tested on the same commit).
