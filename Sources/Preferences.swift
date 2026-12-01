//
//  Preferences.swift
//  Countdown
//
//  Originally created by Sam Soffes on 8/6/15.
//  Ported to modern Swift in 2026.
//

import AppKit
import ScreenSaver

/// Loads and saves `Settings` in the screen saver's own defaults domain. The only place
/// that reads or writes saved settings, and the only place that cleans them up.
final class Preferences {

	static let didChangeNotification = Notification.Name("Countdown.PreferencesDidChange")

	private enum Key {
		// Same key as version 0.1.0, so a date picked in the old version carries over.
		static let date = "Date2"
		static let title = "Title"
		static let finishedMessage = "FinishedMessage"
		static let textColor = "TextColor"
		static let backgroundColor = "BackgroundColor"
		static let showSeconds = "ShowSeconds"
		static let drift = "Drift"
	}

	private let defaults: UserDefaults

	init() {
		// Outside the .saver bundle (the snapshot and check tools) use a separate domain,
		// never the real one.
		let identifier = Bundle(for: Preferences.self).bundleIdentifier ?? "com.samsoffes.countdown.snapshot"
		defaults = ScreenSaverDefaults(forModuleWithName: identifier) ?? .standard
		let fallback = Settings()
		defaults.register(defaults: [
			Key.textColor: fallback.textColorHex,
			Key.backgroundColor: fallback.backgroundColorHex,
			Key.showSeconds: fallback.showSeconds,
			Key.drift: fallback.drift
		])
	}

	func load() -> Settings {
		let fallback = Settings()
		return Settings(
			// Whole seconds only. The date picker keeps fractions of a second, which would
			// hold 00 on screen for an extra second after the chosen time.
			date: (defaults.object(forKey: Key.date) as? Double).map { Date(timeIntervalSince1970: floor($0)) },
			title: Self.cleanLines(defaults.string(forKey: Key.title) ?? ""),
			finishedMessage: Self.cleanLines(defaults.string(forKey: Key.finishedMessage) ?? ""),
			// A color that isn't six hex digits reads as the default, which is also what the
			// options sheet shows for it.
			textColorHex: Palette.validHex(defaults.string(forKey: Key.textColor)) ?? fallback.textColorHex,
			backgroundColorHex: Palette.validHex(defaults.string(forKey: Key.backgroundColor)) ?? fallback.backgroundColorHex,
			showSeconds: defaults.bool(forKey: Key.showSeconds),
			drift: defaults.bool(forKey: Key.drift)
		)
	}

	/// Writes the settings to disk and tells any running countdown views to reload them.
	func save(_ settings: Settings) {
		if let date = settings.date {
			defaults.set(date.timeIntervalSince1970, forKey: Key.date)
		} else {
			defaults.removeObject(forKey: Key.date)
		}
		defaults.set(settings.title, forKey: Key.title)
		defaults.set(settings.finishedMessage, forKey: Key.finishedMessage)
		defaults.set(settings.textColorHex, forKey: Key.textColor)
		defaults.set(settings.backgroundColorHex, forKey: Key.backgroundColor)
		defaults.set(settings.showSeconds, forKey: Key.showSeconds)
		defaults.set(settings.drift, forKey: Key.drift)
		defaults.synchronize()
		NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
	}

	/// Most lines a title or finished message shows. Lines past this join the last one.
	static let maxLines = 10

	/// Each line trimmed, with blank lines dropped, and at most `maxLines` lines.
	private static func cleanLines(_ text: String) -> String {
		var lines = text.components(separatedBy: .newlines)
			.map { $0.trimmingCharacters(in: .whitespaces) }
			.filter { !$0.isEmpty }
		if lines.count > maxLines {
			lines = lines.prefix(maxLines - 1) + [lines.dropFirst(maxLines - 1).joined(separator: " ")]
		}
		return lines.joined(separator: "\n")
	}
}
