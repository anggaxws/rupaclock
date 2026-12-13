# RupaClock for macOS

*Time, beautifully simple.*

RupaClock shows your local date and time directly on the wallpaper. Drag the clock into place, then click through it to use the desktop. It runs offline as a menu bar app with no account or third-party runtime dependencies.

[**Download RupaClock for Mac (.dmg)**](https://github.com/anggaxws/rupaclock/releases/download/v1.0.0/RupaClock-1.0.0.dmg) · [Release notes and checksum](https://github.com/anggaxws/rupaclock/releases/tag/v1.0.0)

![Orbit preview showing white geometric lettering over a mountain landscape](assets/rupaclock.png)

- Choose **Orbit** for geometric lettering across the weekday, date and time, **Stencil** for cutout capitals, **Editorial** for a large serif time or **Compact** for a single line.
- Pick small, medium or large text in white or black.
- Place one clock on any connected display and restore its settings on the next launch.

## Install on macOS

The same download works with Apple silicon and Intel Macs targeting macOS 11 or later. No Rust installation or Terminal commands are needed.

1. Open the downloaded DMG. Quit any running copy of RupaClock or its predecessor, Desktop Clock.
2. Drag **RupaClock** onto the **Applications** shortcut and eject the disk image.
3. Launch **RupaClock** from Applications. Choose a face, drag the clock into place and click **Done**.

**First launch** — This build is ad hoc signed and has no Apple notarization. If macOS says it cannot verify the developer, confirm you downloaded the official release. Only if you trust the app, follow [Apple’s guidance](https://support.apple.com/en-us/102445) for **System Settings → Privacy & Security → Open Anyway**.

## How it works

The clock follows the Mac’s language, time zone and time format. It schedules one update at the next minute boundary and recalculates the time after wake or system changes. It displays no seconds and runs no animation loop.

During editing the preview sits above ordinary windows. Once saved, it moves behind them and passes clicks to the desktop. If you disconnect its display, the clock falls back to the primary display. Reconnect the original display to restore the position, provided its identifier stays the same and you haven't saved another placement.

## Place and edit the clock

<img src="assets/clock-settings.png" width="432" alt="RupaClock settings with Orbit, medium size, white text and the menu bar icon selected">

1. On first launch, select the face, size and color. The desktop preview updates as you make changes.
2. Drag the clock itself to move it. Click the preview and use the arrow keys to adjust its center one point at a time. **Reset Position** centers it on the primary display.
3. Choose **Done** or press Return to save. To discard changes, press Escape, choose **Cancel** or close the panel. Canceling the initial setup hides the unsaved preview.
4. To edit again, choose **Edit Clock** from the clock icon in the menu bar or reopen the running app. Choose **Quit RupaClock** to stop it. Quitting discards pending edits.

## Hide the menu bar icon

RupaClock already stays out of the Dock. To hide its menu bar icon too, open **Edit Clock**, clear **Show clock icon in menu bar** and choose **Done**. The desktop clock keeps running. The app remembers your choice in macOS preferences across launches.

To restore the icon, double-click **RupaClock.app** in Finder while the clock is running, check the box and choose **Done**. You can also choose **Quit App** directly in the editor. Cancel leaves the icon unchanged.

## Build and launch

On a Mac with Xcode Command Line Tools and stable Rust installed, run these commands from the repository root.

```sh
./build.sh
open "target/RupaClock.app"
```

The script uses the project-local Rust toolchain in `.tools/cargo/bin` if present, otherwise Cargo on your PATH. It runs the tests, builds an optimized executable for the current Mac, assembles the bundle, validates its property list and verifies the ad hoc signature.

You can also double-click **RupaClock.app** in `target` after building. Quit the old copy before testing a rebuild. The deployment target is macOS 11. Testing so far covers one Apple silicon Mac. The local bundle has no Developer ID signature or notarization.

### Build a universal DMG

With the same Rust toolchain as the build script, install both targets and run the packaging script.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
./package.sh
```

[package.sh](package.sh) runs the tests, combines both architectures, signs the universal app locally and creates a compressed DMG with an Applications shortcut. It mounts the image read-only to check the signature, architectures and shortcut. The disk image and its SHA-256 checksum appear in `target/`. The [icon generator](packaging/icon.m) draws the app icon during the build.

## Configuration and troubleshooting

| Symptom | Action |
| --- | --- |
| The clock is hidden or hard to see | Open **Edit Clock**, reset the position and choose a contrasting text color. |
| Setup appears again | Missing, invalid or unreadable preferences trigger first setup. Check the settings file and its permissions. |
| Saving fails | Check write access to the settings directory. Choose **Retry** to save again or **Cancel** to return to the previous state. |
| Weekday letters look different in another language | Orbit covers English and German weekdays and months, digits 0–9, AM/PM and common separators. If a character is unavailable, only that row uses the standard font. Stencil cuts apply only to ASCII weekdays. |

RupaClock keeps the original Desktop Clock settings directory so upgrades preserve your face and placement. Preferences live in `~/Library/Application Support/DesktopClock/settings`. To start fresh, quit the app, move that file to a backup location and reopen the app. To uninstall, quit and remove the app bundle. Keep the settings file if you want to reuse your layout.

## Technical reference

| File | Responsibility |
| --- | --- |
| [Rust core](src/main.rs) | Settings validation and storage, face rows, sizing, bounds, minute timing and unit tests |
| [Orbit lettering](src/Orbit.h) | Scalable weekday, date and time outlines cached per row |
| [AppKit integration](src/Clock.m) | Native windows, menu, keyboard and mouse input, accessibility, localized text, drawing and system notifications |
| [Cargo manifest](Cargo.toml) and [lockfile](Cargo.lock) | Package metadata, release optimization and locked dependency versions |
| [Build script](build.rs) | Compile Objective-C with Clang and link AppKit, Foundation and CoreGraphics into the Rust executable |
| [Bundle builder](build.sh) and [property list](Info.plist) | Local packaging, app identity, menu bar behavior and signing |
| [Idle measurement](measure-idle.sh) | Timed CPU and physical memory measurements for a temporary clock |

### Data and control flow

Rust starts AppKit through `run_clock`. The app delegate holds separate saved and draft settings. AppKit measures localized text, then Rust scales it to fit the visible desktop and clamps its center to keep the clock inside the available space. The native view draws the resulting rows.

The version 1 settings record contains seven whitespace-separated fields in order. They are the version, display ID, face index, size index, color index and center coordinates X and Y in points relative to the display origin. Size indices 0–2 select small, medium and large. Colors 0 and 1 select white and black. Saving writes a temporary file before renaming it over the previous record.

When changing the Rust interface, keep the C declarations and Rust field order and widths aligned. Adding a face also requires updating the settings validator, native picker, localized row mapping, tests and measurement script.

### Tests and manual checks

Run `cargo test --locked` with Cargo on PATH or use `./build.sh`. Six tests cover settings round trips and malformed input, edge clamping, long weekdays, all size options, face row mapping and minute boundaries. The build script also runs [native Orbit tests](tests/orbit.m) for English and German weekday and month names, separators, 12-hour and 24-hour times, digit spacing and unsupported text.

Check these behaviors on macOS before release.

- Verify all four faces on light and dark wallpapers, with long weekday names and both time formats.
- Test each corner, arrow keys, Cancel, click-through and relaunch. Check that the restored center is within one point on unchanged displays.
- Move between displays, disconnect and reconnect, and change resolution. Check Spaces and Show Desktop.
- Check midnight, daylight-saving changes, manual clock changes and wake. Aim to display the correct time within one second.
- Test independent display sleep. Check that updates pause while the clock’s display sleeps and continue if only the other display sleeps.

### Measure idle cost

Quit other copies and build the release executable first. For a 30-minute Stencil run after two minutes of warm-up, run the following command.

```sh
./measure-idle.sh 0 1800 120
```

The arguments specify the face (0 Stencil, 1 Editorial, 2 Compact, 3 Orbit), measurement duration and warm-up duration, both in seconds. The defaults are `0 120 120`.

The script starts a temporary clock with isolated preferences in `target/idle.*`. It samples cumulative CPU time with `ps` and reads the current and lifetime peak physical footprint with `vmmap`. It stops only the temporary clock and leaves its directory in the ignored build output.

| Metric | Proposed idle limit | Preliminary Stencil result |
| --- | --- | --- |
| Mean CPU, one core | ≤ 0.1% | 0.015% |
| Physical footprint | ≤ 30 MiB after warm-up | 22.4M current, 23.5M lifetime peak as reported by vmmap |

The sample covered 65 seconds after a 120-second warm-up with the editor closed. A separate first-run process peaked at 62.8M. Short samples have limited CPU precision, and lifetime peaks include startup. These figures do not establish battery life or performance across all faces.

For release validation, run each face three times for 30 minutes on battery with a static wallpaper and one display. Record hardware, macOS version, brightness and power mode. Use Instruments to inspect wakeups, energy impact, post-warm-up memory and WindowServer activity. Compare against equal-duration runs with the app closed. The full benchmark and multi-display checks remain pending.

## License

Released under the [MIT License](LICENSE).
