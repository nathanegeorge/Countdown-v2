//
//  main.swift (check tool)
//  Runs the screen saver through layout and timing cases and fails if anything is cut
//  off, off screen or wrong. Run with `./build.sh check`.
//

import AppKit
import ScreenSaver

_ = NSApplication.shared
var failures = 0

func expect(_ ok: Bool, _ name: String, _ detail: String) {
	print("\(ok ? "PASS" : "FAIL")  \(name)  (\(detail))")
	if !ok { failures += 1 }
}


// MARK: - Time math, without a screen

/// The display for a date `offset` seconds from a fixed whole-second moment.
func display(at offset: Double, showSeconds: Bool = true, finishedMessage: String = "") -> CountdownDisplay {
	let now = Date(timeIntervalSince1970: 1_800_000_000)
	let settings = Settings(date: now.addingTimeInterval(offset), finishedMessage: finishedMessage, showSeconds: showSeconds)
	return CountdownDisplay.at(now, settings: settings)
}

func expectDisplay(_ name: String, _ actual: CountdownDisplay, _ expected: CountdownDisplay) {
	expect(actual == expected, name, "\(actual)" + (actual == expected ? "" : ", expected \(expected)"))
}

expectDisplay("no date", CountdownDisplay.at(Date(), settings: Settings()), .needsDate)
expectDisplay("1 day, 1 hour, 1 minute, 1 second left", display(at: 90_061), .counting(days: 1, hours: 1, minutes: 1, seconds: 1))
expectDisplay("no seconds, rounds 61 seconds up to 2 minutes", display(at: 61, showSeconds: false), .counting(days: 0, hours: 0, minutes: 2, seconds: 0))
expectDisplay("no seconds, last second still shows 1 minute", display(at: 1, showSeconds: false), .counting(days: 0, hours: 0, minutes: 1, seconds: 0))
expectDisplay("at the chosen second, shows the message", display(at: 0, finishedMessage: "Done!"), .finished(message: "Done!"))
expectDisplay("at the chosen second, no message, counts from 00", display(at: 0), .counting(days: 0, hours: 0, minutes: 0, seconds: 0))
expectDisplay("counts up 2 days 5 seconds after", display(at: -172_805), .counting(days: 2, hours: 0, minutes: 0, seconds: 5))
// Capped at 10^15 seconds, so a date far beyond that can't overflow.
expectDisplay("a date far in the future doesn't overflow", display(at: 1e300), .counting(days: 11_574_074_074, hours: 1, minutes: 46, seconds: 40))
expectDisplay("a date that isn't a number shows 00", display(at: .nan), .counting(days: 0, hours: 0, minutes: 0, seconds: 0))

// Across a daylight-saving change the numbers should still match the real time left.
// The date is one day after the next change in Chicago, so exactly one change falls in between.
do {
	NSTimeZone.default = TimeZone(identifier: "America/Chicago")!
	let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
	let change = TimeZone.current.nextDaylightSavingTimeTransition(after: now)!
	let seconds = Int(floor(change.timeIntervalSince(now))) + 86_400 + 5
	let settings = Settings(date: now.addingTimeInterval(Double(seconds)))
	expectDisplay("across a daylight-saving change", CountdownDisplay.at(now, settings: settings),
		.counting(days: seconds / 86_400, hours: seconds % 86_400 / 3_600, minutes: seconds % 3_600 / 60, seconds: seconds % 60))
	NSTimeZone.resetSystemTimeZone()
	NSTimeZone.default = TimeZone.current
}


// MARK: - Saved settings

/// Saves `settings` and loads them back, as the screen saver would.
func roundTrip(_ configure: (inout Settings) -> Void) -> Settings {
	var settings = Settings()
	configure(&settings)
	Preferences().save(settings)
	return Preferences().load()
}

do {
	let loaded = roundTrip { $0.date = Date(timeIntervalSince1970: 1_800_000_000.614) }
	expect(loaded.date?.timeIntervalSince1970 == 1_800_000_000, "saved date loads in whole seconds", "\(loaded.date?.timeIntervalSince1970 ?? 0)")
}
do {
	let loaded = roundTrip { $0.title = "Launch\nday"; $0.finishedMessage = " Line 1 \n\n Line 2\n" }
	expect(loaded.title == "Launch\nday" && loaded.finishedMessage == "Line 1\nLine 2", "line breaks kept, blank lines and spaces trimmed", "\(loaded.title.debugDescription), \(loaded.finishedMessage.debugDescription)")
}
do {
	let loaded = roundTrip { $0.finishedMessage = (1...15).map { "Line \($0)" }.joined(separator: "\n") }
	let lines = loaded.finishedMessage.components(separatedBy: "\n")
	expect(lines.count == 10 && lines.last == "Line 10 Line 11 Line 12 Line 13 Line 14 Line 15", "15 lines load as 10", "\(lines.count) lines, last \(lines.last!.debugDescription)")
}
do {
	let loaded = roundTrip { $0.textColorHex = "FFF"; $0.backgroundColorHex = "black" }
	expect(loaded.textColorHex == "FFFFFF" && loaded.backgroundColorHex == "000000", "unreadable saved colors load as the defaults", "text \(loaded.textColorHex), background \(loaded.backgroundColorHex)")
}
do {
	let loaded = roundTrip { $0.backgroundColorHex = "#0B1530" }
	expect(loaded.backgroundColorHex == "0B1530", "a color saved with # loads", loaded.backgroundColorHex)
}


// MARK: - Layout on screen

/// A view with the given settings, after its first frame.
func makeView(width: CGFloat, height: CGFloat, configure: (inout Settings) -> Void) -> CountdownView {
	var settings = Settings(date: Date().addingTimeInterval(12 * 86_400 + 3_723), drift: false)
	configure(&settings)
	Preferences().save(settings)
	let view = CountdownView(frame: NSRect(x: 0, y: 0, width: width, height: height), isPreview: true)!
	view.animateOneFrame()
	view.layoutSubtreeIfNeeded()
	return view
}

/// Everything on screen, and no number squeezed narrower than its text.
func checkLayout(_ name: String, width: CGFloat = 1440, height: CGFloat = 900, configure: (inout Settings) -> Void) {
	let view = makeView(width: width, height: height, configure: configure)
	let frame = view.contentView.frame
	let onScreen = view.bounds.insetBy(dx: -0.5, dy: -0.5).contains(frame)

	let squeezed = view.placeViews.filter { place in
		let label = place.textLabel
		return !place.isHidden && label.frame.width + 0.5 < ceil(label.attributedStringValue.size().width)
	}

	// Every line of the title and message must be inside the screen.
	let lines = [view.titleText, view.messageText].filter { !$0.isHidden }.flatMap(\.lines)
	let linesOffScreen = lines.filter { !view.bounds.insetBy(dx: -0.5, dy: -0.5).contains($0.convert($0.bounds, to: view)) }

	let detail = "content x \(Int(frame.minX))–\(Int(frame.maxX)), y \(Int(frame.minY))–\(Int(frame.maxY)) on \(Int(width))×\(Int(height))"
		+ (squeezed.isEmpty ? "" : ", cut off: \(squeezed.map { $0.detailTextLabel.stringValue }.joined(separator: ", "))")
	expect(onScreen && squeezed.isEmpty && linesOffScreen.isEmpty, name, detail + (linesOffScreen.isEmpty ? "" : ", \(linesOffScreen.count) line(s) off screen"))
}

let longText = "Happy New Year! See you all at the party tonight"

checkLayout("short countdown") { _ in }
checkLayout("1,501 days") { $0.date = Date().addingTimeInterval(1_501 * 86_400) }
checkLayout("99,999 days, no seconds") { $0.date = Date().addingTimeInterval(99_999 * 86_400); $0.showSeconds = false }
checkLayout("long title") { $0.title = "Until the big family reunion up in the mountains next summer" }
checkLayout("long finished message") { $0.date = Date().addingTimeInterval(-60); $0.title = "Launch"; $0.finishedMessage = longText }
checkLayout("very long finished message") { $0.date = Date().addingTimeInterval(-60); $0.finishedMessage = String(repeating: longText + " ", count: 4) }
checkLayout("32:9 ultra-wide, no seconds, title", width: 5_120, height: 1_440) { $0.showSeconds = false; $0.title = "Launch" }
checkLayout("System Settings thumbnail", width: 296, height: 168) { $0.title = "Launch" }
checkLayout("10-line finished message and 2-line title") {
	$0.date = Date().addingTimeInterval(-60)
	$0.title = "Launch\nday"
	$0.finishedMessage = (1...10).map { "Line \($0)" }.joined(separator: "\n")
}
checkLayout("10-line finished message, System Settings thumbnail", width: 296, height: 168) {
	$0.date = Date().addingTimeInterval(-60)
	$0.title = "Launch\nday"
	$0.finishedMessage = (1...10).map { "Line \($0)" }.joined(separator: "\n")
}
checkLayout("4-line title over the countdown, 32:9", width: 5_120, height: 1_440) {
	$0.title = "One\nTwo\nThree\nFour"
}

// A 2-line title shows as 2 lines, each with its own text.
do {
	let view = makeView(width: 1440, height: 900) { $0.title = "Launch\nday" }
	let shown = view.titleText.lines.map(\.stringValue)
	expect(shown == ["Launch", "day"], "2-line title shows 2 lines", "\(shown)")
}

// A saved color the screen saver can't read should be drawn as the default, which is also
// what the options sheet shows, not as white.
do {
	let view = makeView(width: 1440, height: 900) { $0.backgroundColorHex = "black" }
	let rgb = view.backgroundColor.usingColorSpace(.sRGB)!
	let isBlack = rgb.redComponent == 0 && rgb.greenComponent == 0 && rgb.blueComponent == 0
	expect(isBlack, "unreadable saved background color is drawn black", String(format: "drawn as %.0f %.0f %.0f", rgb.redComponent * 255, rgb.greenComponent * 255, rgb.blueComponent * 255))
}

// Turning drift on in a view that is already running should start from the center.
do {
	let view = makeView(width: 1440, height: 900) { _ in }
	Thread.sleep(forTimeInterval: 2)
	var settings = Preferences().load()
	settings.drift = true
	Preferences().save(settings)
	view.animateOneFrame()
	let x = view.centerXConstraint?.constant ?? 0
	let y = view.centerYConstraint?.constant ?? 0
	expect(abs(x) < 2 && abs(y) < 2, "drift turned on while running", "first offset x \(Int(x)), y \(Int(y))")
}

// A date saved with a fraction of a second (the date picker keeps them) that has just
// passed should show the finished message, not one more second of 00 00 00 00.
do {
	while Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1) < 0.6 { Thread.sleep(forTimeInterval: 0.02) }
	let justPassed = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970) + 0.3)
	let view = makeView(width: 1440, height: 900) { $0.date = justPassed; $0.finishedMessage = "Done!" }
	let showsMessage = !view.messageText.isHidden && view.messageText.text == "Done!"
	expect(showsMessage, "date with a fraction of a second, just passed", showsMessage ? "shows the message" : "still counting")
}

// Leave the check tool's own settings empty again.
ScreenSaverDefaults(forModuleWithName: "com.samsoffes.countdown.snapshot")?.removePersistentDomain(forName: "com.samsoffes.countdown.snapshot")
_ = try? Process.run(URL(fileURLWithPath: "/usr/bin/defaults"), arguments: ["-currentHost", "delete", "com.samsoffes.countdown.snapshot"])

print(failures == 0 ? "All checks passed." : "\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
