# RupaClock for macOS

*Time, beautifully simple.*

RupaClock puts a clock, calendar and battery indicator on your Mac wallpaper. Pick the widgets you want and drag each into place. Saved widgets let clicks pass through. It runs offline as a menu bar app with no account or third-party runtime dependencies.

[**Download RupaClock for Mac (.dmg)**](https://github.com/anggaxws/rupaclock/releases/download/v1.2.0/RupaClock-1.2.0.dmg) · [Release notes and checksum](https://github.com/anggaxws/rupaclock/releases/tag/v1.2.0)

![A weekly calendar, Orbit clock and battery ring showing 78%](assets/rupaclock.png)

- Choose **Orbit** for geometric lettering across the weekday, date and time, **Stencil** for cutout capitals, **Editorial** for a large serif time or **Compact** for a single line.
- Pick small, medium or large text in white or black.
- Place each widget on any connected display. RupaClock remembers visibility, style, position, size and color separately.
- See today highlighted on a calendar that follows your Mac’s first day of the week. No calendar account or event access is required.
- Connect selected Apple calendars for event dots and **Today’s Agenda**, with an optional 9 AM reminder.
- See your Mac’s internal battery percentage and whether it is charging, plugged in, fully charged or running on battery.

## Install on macOS

The same download works with Apple silicon and Intel Macs targeting macOS 11 or later. No Rust installation or Terminal commands are needed.

1. Open the downloaded DMG. Quit any running copy of RupaClock or its predecessor, Desktop Clock.
2. Drag **RupaClock** onto the **Applications** shortcut and eject the disk image.
3. Launch **RupaClock** from Applications. Choose a face, drag the clock into place and click **Done**.

**First launch** — This build is ad hoc signed and has no Apple notarization. If macOS says it cannot verify the developer, confirm you downloaded the official release. Only if you trust the app, follow [Apple’s guidance](https://support.apple.com/en-us/102445) for **System Settings → Privacy & Security → Open Anyway**.

## Set up your widgets

On first launch, only the clock is enabled. Upgrading from 1.0 keeps your clock settings. Choose **Edit Widgets** from the menu bar or reopen RupaClock in Finder to enable the other widgets.

<img src="assets/clock-settings.png" width="534" alt="Independent Show, Style, Size, Text and Reset controls for each widget">

1. Check only the widgets you want. For a clock alone, check **Clock** and clear **Calendar** and **Battery**. You can also use Calendar or Battery alone.
2. In each checked row, choose a **Style**, **Size** and **Text** color. Hiding a widget preserves those choices and its position for next time.
3. Drag any visible widget to move it. Click it and use the arrow keys to nudge it one point at a time. **Reset** centers only the widget in that row on the primary display.
4. Keep at least one widget visible. Choose **Done** or press Return to save the whole layout. Escape, **Cancel** or closing the panel discards pending changes. Canceling first setup hides the unsaved preview.
5. Choose **Quit RupaClock** in the menu bar or **Quit App** in the editor to stop all widgets. Quitting discards pending changes.

### Widget styles

| Widget | Styles |
| --- | --- |
| Clock | **Stencil** and **Orbit** emphasize the weekday, **Editorial** features large serif numerals, and **Compact** uses one line. |
| Calendar | **Month** shows the full grid, **Week** shows the current seven-day row across month boundaries, and **Today** emphasizes the date. Saved Glass layouts switch to Month. |
| Battery | **Classic** pairs a battery icon with the percentage, **Ring** uses a circular gauge, and **Compact** puts the percentage and power status on one line. |

### Optional calendar sync

In **Edit Widgets**, enable **Calendar** and choose **Calendar Sync… → Connect Apple Calendar**. Grant full calendar access when prompted, then check the calendars you want. RupaClock uses read-only sync. It never creates or edits events. Changes to calendar selection take effect immediately.

A dot marks days with events in **Month**, **Week** and **Today**. The widgets show dates and dots only. Manage events in Apple Calendar. Choose **Calendar Sync… → Disconnect** to clear the selection.

### Today’s Agenda

Choose **Today’s Agenda** from the menu bar or **Edit Widgets → Calendar Sync** for a 20-second summary on the calendar’s display. Scroll to see more than five events. Click × to dismiss early. The popup uses your calendar text color, shows all-day events first and marks ongoing events **Now**.

For an optional daily reminder, enable **Show agenda at 9 AM** under **Calendar Sync**, then click **Done**. While RupaClock is running with Calendar enabled, the reminder appears once per local day with events. Starting or waking after 9 AM catches up that day. Empty days stay quiet.

The popup displays event titles and times from selected calendars, including during screen sharing. RupaClock reads titles for the popup only and keeps them in memory. Disconnecting disables the reminder.

## How it works

The clock follows system language, time zone and time format. One timer schedules the next minute change. When only the calendar needs time updates, the timer waits for local midnight or the enabled morning reminder. The calendar follows the local date and system week start. Calendar sync refreshes when macOS reports changes.

The battery widget listens for macOS power notifications while enabled. Battery-only mode uses no app timer. RupaClock stops monitoring power when you hide Battery and pauses updates during display sleep. It refreshes after wake and relevant system changes.

Previews sit above ordinary windows while editing. Saved widgets sit behind them. Disconnecting a display temporarily moves affected widgets to the primary display. Reconnecting restores their positions if the display identifier stays the same and you haven't saved another placement.

## Hide the menu bar icon

RupaClock already stays out of the Dock. To hide its menu bar icon too, open **Edit Widgets**, clear **Show clock icon in menu bar** and choose **Done**. Your widgets keep running. The app remembers your choice in macOS preferences across launches.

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
| The clock is hidden or hard to see | Open **Edit Widgets**, reset the position and choose a contrasting text color. |
| Battery says “No internal battery” | This widget reads the Mac’s built-in battery. Hide it on desktop Macs. |
| Setup appears again | Missing, invalid or unreadable preferences trigger first setup. Check the settings file and its permissions. |
| Saving fails | Check write access to the settings directory. Choose **Retry** to save again or **Cancel** to return to the previous state. |
| Weekday letters look different in another language | Orbit covers English and German weekdays and months, digits 0–9, AM/PM and common separators. If a character is unavailable, only that row uses the standard font. Stencil cuts apply only to ASCII weekdays. |

RupaClock keeps the original Desktop Clock settings directory so upgrades preserve your face and placement. Preferences live in `~/Library/Application Support/DesktopClock/settings`. To start fresh, quit the app, move that file to a backup location and reopen the app. To uninstall, quit and remove the app bundle. Keep the settings file if you want to reuse your layout.

## Technical reference

| File | Responsibility |
| --- | --- |
| [Rust core](src/main.rs) | Settings validation and storage, face rows, sizing, bounds, minute timing and unit tests |
| [Today’s Agenda](src/Today.h) | Read-only daily popup and reminder timing |
| [Calendar sync](src/CalendarSync.h) | EventKit permissions and background reads for visible dates |
| [Widget views](src/Widgets.h) | Shared drag handling, calendar grid and internal battery readings |
| [Orbit lettering](src/Orbit.h) | Scalable weekday, date and time outlines cached per row |
| [AppKit integration](src/Clock.m) | Native windows, menu, keyboard and mouse input, accessibility, localized text, drawing and system notifications |
| [Cargo manifest](Cargo.toml) and [lockfile](Cargo.lock) | Package metadata, release optimization and locked dependency versions |
| [Build script](build.rs) | Compile Objective-C with Clang and link AppKit, Foundation, CoreGraphics, QuartzCore and IOKit into the Rust executable |
| [Bundle builder](build.sh) and [property list](Info.plist) | Local packaging, app identity, menu bar behavior and signing |
| [Idle measurement](measure-idle.sh) | Timed CPU and physical memory measurements for a temporary clock |

### Data and control flow

Rust starts AppKit through `run_clock`. The app delegate holds separate saved and draft settings. AppKit measures localized text, then Rust scales it to fit the visible desktop and clamps its center to keep the clock inside the available space. The native view draws the resulting rows.

The version 2 settings file begins with the format version and a visibility mask. Add 1 for Clock, 2 for Calendar and 4 for Battery. The next three lines are version 1 records in that order. RupaClock reads a standalone version 1 record as a clock-only layout and upgrades the file on the next save. Back up the settings file before saving if you plan to downgrade.

Each version 1 settings record contains seven whitespace-separated fields in order. They are the version, display ID, widget-specific style index, size index, color index and center coordinates X and Y in points relative to the display origin. Size indices 0–2 select small, medium and large. Colors 0 and 1 select white and black. Saving writes a temporary file before renaming it over the previous record.

When changing the Rust interface, keep the C declarations and Rust field order and widths aligned. Adding a face also requires updating the settings validator, native picker, localized row mapping, tests and measurement script.

### Tests and manual checks

Run `cargo test --locked` with Cargo on PATH or use `./build.sh`. Eight Rust tests cover clock-only upgrades, all seven visibility combinations, settings round trips and malformed input, edge clamping, long weekdays, all size options, face row mapping and minute boundaries. The build script also runs [native Orbit tests](tests/orbit.m) for English and German weekday and month names, separators, 12-hour and 24-hour times, digit spacing and unsupported text.

Run [the widget integration test](tests/widgets.sh) with `./tests/widgets.sh` in a logged-in Mac session. It briefly opens native windows with isolated settings. It checks leap day, battery states, clock-only upgrades, all seven visibility combinations, independent styles, week boundaries, event markers across daylight saving changes, agenda layout and timing, save and cancel, sleep and timer behavior.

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

The arguments specify the face (0 Stencil, 1 Editorial, 2 Compact, 3 Orbit), measurement duration and warm-up duration, both in seconds. The optional fourth argument is the visibility mask. Defaults are `0 120 120 1`. To measure all three widgets with Orbit, use `./measure-idle.sh 3 65 120 7`.

The script starts a temporary clock with isolated preferences in `target/idle.*`. It samples cumulative CPU time with `ps` and reads the current and lifetime peak physical footprint with `vmmap`. It stops only the temporary clock and leaves its directory in the ignored build output.

| Metric | Proposed idle limit | v1.1.0 Orbit, Calendar and Battery | Previous clock-only Stencil result |
| --- | --- | --- | --- |
| Mean CPU, one core | ≤ 0.1% | 0.015% | 0.015% |
| Physical footprint | ≤ 30 MiB after warm-up | 16.1M current and peak | 22.4M current, 23.5M lifetime peak as reported by vmmap |

Each sample covered 65 seconds after a 120-second warm-up with the editor closed. A separate earlier first-run process peaked at 62.8M. The samples used different layouts and are not a controlled comparison. Short samples have limited CPU precision, and lifetime peaks include startup. These figures do not establish battery life or performance across all faces.

For release validation, run each face three times for 30 minutes on battery with a static wallpaper and one display. Record hardware, macOS version, brightness and power mode. Use Instruments to inspect wakeups, energy impact, post-warm-up memory and WindowServer activity. Compare against equal-duration runs with the app closed. The full benchmark and multi-display checks remain pending.

## License

Released under the [MIT License](LICENSE).
