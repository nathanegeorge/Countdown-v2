# Code review and bug fixes for 0.2.3

This review covered all of the Countdown 0.2.2 code. It found six confirmed bugs, and all six are fixed in [0.2.3](https://github.com/nathanegeorge/Countdown-v2/releases/tag/v0.2.3). One suspected bug couldn't be reproduced, so it was left alone.

## How the bugs were found

Two reviewers read all the code independently, on different models, without seeing each other's findings. Each finding they marked as confirmed was then reproduced again before anything was changed. Each fix had to make a failing check pass.

## Bugs fixed

### 1. Long text ran off screen and could crash the screen saver

**Severity:** high

- **Symptom:** A finished message like "Congratulations on your retirement!" or a title of about 50 characters or more ran past the right edge of the screen. It pushed the countdown numbers off screen with it.
- **Crash:** In a test that hosts the screen saver in a window, the way macOS does, the old code crashed with `NSInternalInconsistencyException`. The crash came after AppKit logged "constraint … exceeds internal limits".
- **Root cause:** The width limit was written as "90% of the view's own width". Auto Layout met it by making the view wider instead of shortening the text, and inside a window the view kept growing without end.
- **How it was found:** The first two fix attempts assumed the stack view was overriding the limit, and both failed. A minimal test then showed that even a plain text field, outside any stack view, ignored the limit, which exposed the real cause.
- **Fix:** The limit is now a fixed number of points, recalculated whenever the screen size changes. Long text first shrinks to fit, down to half its normal size. Text still too long after that ends in "…".
- **Verified:** The crash test now runs without crashing, and the message spans `x=96…1345` on a 1,440-point screen. A 200-character message ends in "…" inside the screen.

### 2. Text taller than the screen on 32:9 ultra-wide displays

**Severity:** medium

- **Symptom:** On a 5120×1440 display with seconds hidden, the content spanned `y=-10…1451`, so DAYS, HOURS and MINUTES were cut off at the bottom.
- **Root cause:** Every font size was calculated from the screen width alone.
- **Fix:** Font sizes now use the smaller of the screen width and twice its height. 16:10 and 16:9 screens look exactly as before.
- **Verified:** On the same display the content now spans `y=310…1130`.

### 3. Turning drift on made the preview jump

**Severity:** low

- **Symptom:** When drift was switched on in Options, a running preview jumped instead of easing out from the center. The longer the preview had been running, the bigger the jump.
- **Root cause:** The drift's start time was set only once, when the view was created.
- **Fix:** The start time now resets every time drift is switched on.
- **Verified:** The first offset after switching drift on went from 11 points to 0.

### 4. The finished message appeared one second late

**Severity:** low

- **Symptom:** At the chosen time, the screen kept showing 00 00 00 00 for one more second. With no finished message set, a count-up showed 00 for two seconds.
- **Root cause:** The date picker saves fractions of a second, such as `…614.35`.
- **Fix:** The saved date is now read in whole seconds, which also corrects dates that were already saved.
- **Verified:** A date that had just passed showed "still counting" before the fix and "shows the message" after.

### 5. A typo in a build option did nothing

**Severity:** developer only

- **Symptom:** `./build.sh instal` built the screen saver, installed nothing and exited successfully.
- **Fix:** An unknown option now stops the build with an error that lists the valid options.

### 6. Installing failed without a Screen Savers folder

**Severity:** developer only

- **Symptom:** `./build.sh install` failed when `~/Library/Screen Savers` didn't exist.
- **Fix:** The script now creates the folder before copying.
- **Verified:** Installed into a home folder that had no Screen Savers folder.

## Not fixed

A reviewer suspected that quitting the full-screen screen saver might also close the preview in System Settings, if both run in the same process. It couldn't be reproduced, so nothing was changed. If the preview ever goes blank after a full-screen preview, please open an issue.

## How the fixes were verified

- **`./build.sh check`:** This new command renders the screen saver in 10 situations and fails if any text is cut off, off screen or late. The situations are:
  - short and very large day counts
  - long titles and finished messages
  - a 32:9 ultra-wide display
  - the System Settings thumbnail
  - turning drift on while running
  - a date saved with a fraction of a second
- **Before and after:** Five checks failed before the fixes, and all 10 passed after them. They were run again on the release build.
- **Commit order:** The failing checks were committed before the fixes, so the history shows each bug and then its fix. The commits are:
  - "Add ./build.sh check with layout and timing checks"
  - "Add checks for a very long message and a fractional date"
  - "Fix text running off screen, ultra-wide layout and drift jump"
- **By eye:** The long-title, long-message, very-long-message and ultra-wide layouts were rendered and checked.
- **Release:** The published zip was downloaded and confirmed to be signed, universal (Apple Silicon and Intel) and version 0.2.3.
