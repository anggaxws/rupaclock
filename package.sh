#!/bin/sh
# Build a universal disk image. The release executable in target/release stays native.
set -eu
cd "$(dirname "$0")"
if [ -x .tools/cargo/bin/cargo ]; then
    export CARGO_HOME="$PWD/.tools/cargo" RUSTUP_HOME="$PWD/.tools/rustup"
    export PATH="$CARGO_HOME/bin:$PATH"
fi
export MACOSX_DEPLOYMENT_TARGET=11.0
./build.sh
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
grep -Fxq "version = \"$version\"" Cargo.toml
for arch in aarch64 x86_64; do
    cargo build --locked --release --target "$arch-apple-darwin"
done
stage=$(mktemp -d "$PWD/target/package.XXXXXXXX")
app="$stage/Desktop Clock.app"
ditto "target/Desktop Clock.app" "$app"
bin="$app/Contents/MacOS/desktop-clock"
lipo -create target/aarch64-apple-darwin/release/desktop-clock \
    target/x86_64-apple-darwin/release/desktop-clock -output "$bin"
verify_universal() {
    archs=$(lipo -archs "$1")
    echo "Architectures: $archs"
    for arch in arm64 x86_64; do
        echo "$archs" | grep -qw "$arch" || return 1
    done
}
verify_universal "$bin"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
ln -s /Applications "$stage/Applications"
name="Desktop-Clock-$version-universal.dmg"
hdiutil create -ov -format UDZO -fs HFS+ -volname "Desktop Clock" -srcfolder "$stage" "target/$name"
hdiutil verify "target/$name"
mount=$(mktemp -d "$PWD/target/mount.XXXXXXXX")
hdiutil attach -nobrowse -readonly -mountpoint "$mount" "target/$name"
trap 'hdiutil detach "$mount"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
codesign --verify --strict --all-architectures "$mount/Desktop Clock.app"
verify_universal "$mount/Desktop Clock.app/Contents/MacOS/desktop-clock"
hdiutil detach "$mount"
trap - EXIT
cd target
shasum -a 256 "$name" > "$name.sha256"
cat "$name.sha256"
