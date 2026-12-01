//
//  main.swift (snapshot tool)
//  Renders the screen saver and its options sheet to PNG files, so changes can be
//  checked without installing. Run with `./build.sh snapshot`.
//

import AppKit
import ScreenSaver

_ = NSApplication.shared
let outputDirectory = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let size = NSSize(width: 1440, height: 900)

func write(_ view: NSView, to name: String) {
	view.layoutSubtreeIfNeeded()
	guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
	view.cacheDisplay(in: view.bounds, to: rep)
	let url = URL(fileURLWithPath: outputDirectory).appendingPathComponent("\(name).png")
	try? rep.representation(using: .png, properties: [:])?.write(to: url)
	print("Wrote \(url.path)")
}

/// Renders the screen saver with the default settings, changed by `configure`.
func render(_ name: String, configure: (inout Settings) -> Void = { _ in }) {
	var settings = Settings()
	settings.drift = false
	configure(&settings)
	Preferences().save(settings)
	guard let view = CountdownView(frame: NSRect(origin: .zero, size: size), isPreview: true) else { return }
	view.animateOneFrame()
	write(view, to: name)
}

let future = Date().addingTimeInterval(123 * 86_400 + 4 * 3_600 + 5 * 60 + 6)

render("1-no-date")
render("2-default") { $0.date = future }
render("3-title-amber-midnight-no-seconds") {
	$0.date = future
	$0.title = "Until Launch Day"
	$0.textColorHex = "FFB000"
	$0.backgroundColorHex = "0B1530"
	$0.showSeconds = false
}
render("4-finished") {
	$0.date = Date().addingTimeInterval(-60)
	$0.title = "Launch Day"
	$0.finishedMessage = "It’s here!"
}
render("5-counting-up") { $0.date = Date().addingTimeInterval(-(3 * 86_400 + 90)) }
render("6-multiline") {
	$0.date = Date().addingTimeInterval(-60)
	$0.title = "Launch Day"
	$0.finishedMessage = "It’s here!\nThank you, everyone\nSee you at the party"
}

// The options sheet, filled from the last settings above.
if let view = CountdownView(frame: NSRect(origin: .zero, size: size), isPreview: true),
   let sheet = view.configureSheet,
   let content = sheet.contentView {
	sheet.layoutIfNeeded()
	write(content, to: "7-options-sheet")
}

// Leave the snapshot tool's own settings at their defaults again.
Preferences().save(Settings())
