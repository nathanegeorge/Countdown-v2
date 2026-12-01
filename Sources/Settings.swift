//
//  Settings.swift
//  Countdown
//

import Foundation

/// Everything the user picks in Screen Saver Options. `Preferences` loads and saves it.
/// A loaded value is already cleaned up, so the screen saver can show it as is.
struct Settings: Equatable {
	/// The date to count to, in whole seconds. Nil until the user picks one.
	var date: Date?

	/// Shown above the numbers. Hidden when empty. May have line breaks.
	var title = ""

	/// Shown once the date has passed. When empty, the screen saver counts up instead.
	/// May have line breaks.
	var finishedMessage = ""

	/// Six hex digits, such as "FFB000".
	var textColorHex = Palette.text[0].hex
	var backgroundColorHex = Palette.background[0].hex

	var showSeconds = true

	/// Slowly moves the countdown around the screen to avoid burn-in.
	var drift = true
}
