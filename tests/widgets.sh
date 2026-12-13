#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ -x .tools/cargo/bin/rustc ]; then
    export CARGO_HOME="$PWD/.tools/cargo" RUSTUP_HOME="$PWD/.tools/rustup"
    export PATH="$CARGO_HOME/bin:$PATH"
fi
mkdir -p target
rustc --edition 2021 --crate-type staticlib -A dead_code src/main.rs -o target/liblayout.a
clang -mmacosx-version-min=11.0 -fobjc-arc -Wall tests/widgets.m target/liblayout.a -framework EventKit -framework AppKit -framework Foundation \
    -framework QuartzCore -framework IOKit -framework CoreGraphics -framework Security -o target/widgets-test
tmp=$(mktemp -d "$PWD/target/widget-test.XXXXXXXX")
settings="$tmp/Library/Application Support/DesktopClock"
mkdir -p "$settings"
echo '1 0 3 1 0 0 0' > "$settings/settings"
HOME="$tmp" target/widgets-test -GlassCalendars "()"
