# Countdown

A macOS screen saver that counts down to any date. If the date has passed, it counts up from it, or shows a message of your choice.

This is a 2026 port of [soffes/Countdown](https://github.com/soffes/Countdown) 0.1.0. The original was written in Swift 2.2 in 2016 and no longer builds. It also ran only on Intel Macs.

## Installation

**[Download the latest release](../../releases/latest).** Unzip it and double-click `Countdown.saver`. Then pick **Countdown** in System Settings › Screen Saver and click **Options…** to set your date.

The screen saver isn't signed with an Apple Developer ID, so the first time you open it macOS says it can't verify the developer. To install it anyway:

1. Click **Done** on the warning. Don't move it to the Trash.
2. Open System Settings › Privacy & Security, scroll down, and click **Open Anyway** next to the message about Countdown.
3. Double-click `Countdown.saver` again.

Or remove the download flag in Terminal, then double-click it again:

```bash
xattr -dr com.apple.quarantine ~/Downloads/Countdown.saver
```

If you're upgrading from 0.1.0, remove the old version from `~/Library/Screen Savers` first. Both versions use the same identifier, so they can't be installed together. If **Options…** doesn't open after upgrading, log out and back in.

## What's new in 0.3.0

- Titles and finished messages can have more than one line. Press Option-Return in Options to start a new line. Each one shows up to 10 lines.
- If the lines would make the countdown taller than the screen, everything shrinks just enough to fit.
- The Title and message fields in Options are taller, so you can see the lines you type.

## What's new in 0.2.4

- Countdowns that cross a daylight-saving change are no longer off by one hour. Counting up from a date before the change had the same problem.
- Titles and finished messages with line breaks show on one line. Before, they could run off the top and bottom of the screen.
- A saved color the screen saver can't read now falls back to the default, white text on black. Before, it could turn the background white and hide the text.

## What's new in 0.2.3

- Long titles and finished messages shrink to fit the screen, and very long ones end in "…". Before, they could run off the edge, and could crash the screen saver.
- On 32:9 ultra-wide displays, the countdown no longer runs past the top and bottom of the screen.
- Turning on drift in Options no longer makes the preview jump.
- The finished message now appears at the exact second you picked, not one second later.

The [code review report](docs/code-review-0.2.3.md) describes each bug, its cause and how the fix was verified.

## What's new in 0.2.2

- Countdowns of 1,000 days or more no longer cut off the seconds. The numbers shrink just enough to fit the screen.

## What's new in 0.2.1

- The countdown no longer jumps down a little when the screen saver starts with drift on.
- With seconds hidden, minutes round up, so the last minute no longer reads 00 00 00 early.
- Long titles stay fully on screen while drifting.

## What's new in 0.2.0

- **Modern Swift.** Builds with the current toolchain as a universal binary that runs natively on Apple Silicon and Intel. Requires macOS 13 or later.
- **No Xcode needed.** The options sheet is built in code rather than from a `.xib`, so the Command Line Tools are enough.
- **New options** in System Settings › Screen Saver › Options…:
  - Title above the numbers
  - A message to show when the countdown is over. Leave it blank to count up instead.
  - Text color and background color
  - Show or hide seconds. The numbers get bigger without them.
  - Slow drifting to prevent screen burn-in
- **Fixes:**
  - Redraws 4 times a second instead of 30, or 15 with drift on, which uses less battery.
  - Quits when the screen saver stops. Since Sonoma, macOS otherwise leaves copies running in the background.
  - Reaches 00 exactly at the chosen time.
  - Long titles and big numbers no longer get cut off.

On Apple Silicon Macs you'll need to set your date again after upgrading from 0.1.0. 0.1.0 was Intel-only, and macOS keeps settings for Intel screen savers separate from native ones. On Intel Macs your date carries over.

## Building

```bash
./build.sh            # build/Countdown.saver
./build.sh install    # build, then install into ~/Library/Screen Savers
./build.sh snapshot   # also render sample screenshots into build/snapshots
./build.sh check      # also run layout and timing checks; exits 1 if any fail
```

Run `./build.sh check` after changing the layout. It renders the screen saver at several screen sizes, with long titles, long messages and large day counts. It also checks the time across a daylight-saving change. It fails if any text is cut off or off screen, or the time is wrong.

To release a new version:

1. Write the release notes in `docs/releases/<version>.md`, using `docs/releases/0.2.4.md` as a model. Write `{{repo}}` wherever a link needs the repo name.
2. Add a "What's new" section to this README and commit it.
3. Run `./release.sh <version> --dry-run` to bump the version, run the checks and build the zip without publishing anything.
4. Run `./release.sh <version>`. It pushes `main` to both GitHub repos, publishes the release in each, and downloads each zip again to make sure it matches the build.

The snapshot tool renders several states and the options sheet to PNG files. It lets you check a design change without installing. It uses its own settings, never your real ones.

## Customizing

| To change… | Edit |
| --- | --- |
| Colors in the menus | `Sources/Palette.swift` |
| Layout, font sizes, drift speed | `Sources/CountdownView.swift` (`updateFonts`, `updateDrift`) |
| The options sheet | `Sources/ConfigurationWindowController.swift` |
| Saved settings | `Sources/Preferences.swift` |

## License

MIT, see `LICENSE`. Original work © 2015 Sam Soffes.
