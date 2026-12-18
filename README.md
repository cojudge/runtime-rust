# runtime-rust

A Cojudge runtime plugin: run Rust locally without Docker, using the official
Rust toolchain from [rust-lang.org](https://forge.rust-lang.org/infra/other-installation-methods.html#standalone-installers).

```bash
cojudge plugin install cojudge/runtime-rust
```

Checking answers on problems also needs the grader (`cojudge/runtime-java`),
which is installed alongside. The Playground works without it. Requires
Cojudge 0.14.11 or newer.

No system linker, C toolchain or Xcode is needed:

| Platform | Target | Linker |
|---|---|---|
| Linux | `*-unknown-linux-musl` (static) | bundled `rust-lld` |
| Windows | `x86_64-pc-windows-gnu` | bundled `rust-lld` + MinGW objects |
| macOS | `*-apple-darwin` | bundled [Zig](https://ziglang.org) (`cojudge-cc`) |

The archives are built by [`scripts/package.sh`](scripts/package.sh): the
official `rustc` and `rust-std` (and `rust-mingw` on Windows) components from
`static.rust-lang.org`, sha256-checked and merged into one `rust/` sysroot,
plus Zig on macOS. They are attached to this repo's releases. Windows on ARM
uses the x64 build through Windows' x64 emulation.

Rust is distributed under the MIT and Apache 2.0 licenses; Zig under the MIT
license.
