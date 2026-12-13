#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ -x .tools/cargo/bin/cargo ]; then
    export CARGO_HOME="$PWD/.tools/cargo" RUSTUP_HOME="$PWD/.tools/rustup"
    export PATH="$CARGO_HOME/bin:$PATH"
fi
export MACOSX_DEPLOYMENT_TARGET=11.0
cargo test --locked
clang -fobjc-arc -framework AppKit -framework Foundation tests/orbit.m -o target/test-orbit
target/test-orbit
cargo build --locked --release
app="target/Desktop Clock.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" target/Clock.iconset
clang -fobjc-arc -framework AppKit -framework Foundation -framework CoreGraphics packaging/icon.m -o target/make-icon
target/make-icon
iconutil -c icns target/Clock.iconset -o "$app/Contents/Resources/Clock.icns"
cp Info.plist "$app/Contents/"
cp target/release/desktop-clock "$app/Contents/MacOS/desktop-clock.new"
mv -f "$app/Contents/MacOS/desktop-clock.new" "$app/Contents/MacOS/desktop-clock"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
