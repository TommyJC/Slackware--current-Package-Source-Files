#!/bin/bash

# Copyright 2026  Patrick J. Volkerding, Sebeka, Minnesota, USA
# All rights reserved.
#
# Redistribution and use of this script, with or without modification, is
# permitted provided that the following conditions are met:
#
# 1. Redistributions of this script must retain the above copyright
#    notice, this list of conditions and the following disclaimer.
#
#  THIS SOFTWARE IS PROVIDED BY THE AUTHOR ``AS IS'' AND ANY EXPRESS OR IMPLIED
#  WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
#  MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO
#  EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
#  SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
#  PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
#  OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
#  WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
#  OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
#  ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

CWD=$(pwd)

# Find tarballs that need their Rust "vendored":
for file in $CWD/*.tar.gz $CWD/*.tar.xz $CWD/*.tar.lz $CWD/*.tar.zst ; do
  [ -e "$file" ] || continue
  if tar tf "$file" | grep -q Cargo.toml ; then
    if [ "$1" = "--dry-run" ]; then
      echo "Would vendor $(basename "$file")."
      continue
    fi
    # Extract:
    TMPDIR=$(mktemp -d)
    pushd $TMPDIR > /dev/null
    tar xf "$file"
    TREE=$(basename "$file")
    TREE=${TREE%.tar.*}
    # Remove any wiring from a previous run and all vendor dirs, so the
    # vendoring below always rebuilds from scratch:
    if [ -f "$TREE/.cargo/config.toml" ]; then
      sed -i '/^\[source\.crates-io\]$/d; /^replace-with = "vendored-sources"$/d; /^\[source\.vendored-sources\]$/d; /^directory = "vendor"$/d' "$TREE/.cargo/config.toml"
    fi
    find "$TREE" -type d -name vendor -prune -exec rm -rf {} +
    # Vendor the dependencies of the workspace root only:
    ( cd "$TREE"
      cargo vendor-filterer --platform="x86_64-unknown-linux-gnu" --platform="i686-unknown-linux-gnu"
    ) || echo "WARNING: cargo vendor-filterer failed for $file" >&2
    # Point cargo at the vendored crates for an offline build:
    if [ -d "$TREE/vendor" ]; then
      # The upstream tarball may not ship a .cargo/ directory at all,
      # so create it first or cat >> fails with "No such file or directory":
      mkdir -p "$TREE/.cargo"
      cat >> "$TREE/.cargo/config.toml" << EOF

[source.crates-io]
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "vendor"
EOF
    fi
    # Repack the vendored tree, always as .tar.lz:
    tar cf "$TREE.tar" "$TREE"
    plzip -9 "$TREE.tar"
    # Remove the input tarball and move the vendored one in its place:
    touch -r "$file" "$TREE.tar.lz"
    rm -v -f "$file" "${file}.sig"
    mv "$TREE.tar.lz" "$CWD"
    popd > /dev/null
    rm -r $TMPDIR
  fi
done
