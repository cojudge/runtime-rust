#!/usr/bin/env bash
# Build the runtime-rust archives: official Rust components from
# static.rust-lang.org merged into one sysroot under rust/, plus Zig on macOS
# (the linker, so Xcode is not needed). Usage: scripts/package.sh <rust> <zig> <outdir>
set -euo pipefail
RUST=${1:?rust version}; ZIG=${2:?zig version}; OUT=$(realpath -m "${3:?out dir}")
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT" "$WORK/dl"

fetch() { # url -> path in dl/ (verified against the published .sha256)
  local f="$WORK/dl/$(basename "$1")"
  [ -f "$f" ] && { echo "$f"; return; }
  curl -fsSL -o "$f" "$1"
  if curl -fsSL -o "$f.sha256" "$1.sha256" 2>/dev/null; then
    [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$(cut -d' ' -f1 "$f.sha256")" ] || { echo "sha256 mismatch: $1" >&2; exit 1; }
  fi
  echo "$f"
}

merge() { # dest component-tarball...
  local dest=$1; shift
  for t in "$@"; do
    local x="$WORK/x"; rm -rf "$x"; mkdir -p "$x"
    tar -xJf "$t" -C "$x" --strip-components=1
    for c in $(cat "$x/components"); do cp -a "$x/$c/." "$dest/"; done
  done
  rm -rf "$dest/share/doc" "$dest/share/man" "$dest/share/zsh" "$dest/etc" "$dest/libexec" "$dest/manifest-"*
}

build() { # platform host-triple target-triple [zig-arch]
  local plat=$1 host=$2 target=$3 zigarch=${4:-}
  local root="$WORK/$plat"; rm -rf "$root"; mkdir -p "$root/rust"
  local comps=("$(fetch "https://static.rust-lang.org/dist/rustc-$RUST-$host.tar.xz")"
               "$(fetch "https://static.rust-lang.org/dist/rust-std-$RUST-$target.tar.xz")")
  [[ $host == *windows-gnu ]] && comps+=("$(fetch "https://static.rust-lang.org/dist/rust-mingw-$RUST-$host.tar.xz")")
  merge "$root/rust" "${comps[@]}"
  if [ -n "$zigarch" ]; then
    mkdir -p "$root/rust/zig"
    tar -xJf "$(fetch "https://ziglang.org/download/$ZIG/zig-$zigarch-macos-$ZIG.tar.xz")" -C "$root/rust/zig" --strip-components=1
    cat > "$root/rust/bin/cojudge-cc" <<'EOF'
#!/bin/sh
# Linker for rustc on macOS: the bundled Zig (on PATH) as a C compiler driver.
case "$(uname -m)" in arm64|aarch64) t=aarch64-macos ;; *) t=x86_64-macos ;; esac
exec zig cc -target "$t" "$@"
EOF
    chmod +x "$root/rust/bin/cojudge-cc"
  fi
  local name="rust-$RUST-$plat"
  if [[ $plat == win32-* ]]; then
    (cd "$root" && python3 -I -c 'import shutil,sys; shutil.make_archive(sys.argv[1], "zip", ".", "rust")' "$OUT/$name")
  else
    (cd "$root" && tar -cf - rust | xz -T0 -9 > "$OUT/$name.tar.xz")
  fi
  rm -rf "$root"
  echo "built $name"
}

build linux-x64    x86_64-unknown-linux-gnu  x86_64-unknown-linux-musl
build linux-arm64  aarch64-unknown-linux-gnu aarch64-unknown-linux-musl
build win32-x64    x86_64-pc-windows-gnu     x86_64-pc-windows-gnu
build darwin-arm64 aarch64-apple-darwin      aarch64-apple-darwin aarch64
build darwin-x64   x86_64-apple-darwin       x86_64-apple-darwin  x86_64
(cd "$OUT" && sha256sum rust-"$RUST"-* > SHA256SUMS && cat SHA256SUMS)
