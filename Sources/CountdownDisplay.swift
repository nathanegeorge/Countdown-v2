//
//  CountdownDisplay.swift
//  Countdown
//

import Foundation

/// What the screen saver shows at a given moment. Works it out from the settings and the
/// time alone, with no views, so the check tool can test the time math directly.
enum CountdownDisplay: Equatable {
	case needsDate
	case counting(days: Int, hours: Int, minutes: Int, seconds: Int)
	case finished(message: String)

	static func at(_ time: Date, settings: Settings) -> CountdownDisplay {
		guard let date = settings.date else { return .needsDate }

		// Whole seconds, so the countdown reaches 00 exactly at the chosen time.
		let now = Date(timeIntervalSince1970: floor(time.timeIntervalSince1970))
		let hasPassed = now >= date

		if hasPassed && !settings.finishedMessage.isEmpty {
			return .finished(message: settings.finishedMessage)
		}

		// Real elapsed seconds, counting up from the date once it has passed (when there is
		// no finished message). Not calendar days, which are 23 or 25 hours long when the
		// clocks change and would put the countdown an hour off. Capped so a date thousands
		// of years away can't overflow.
		let interval = abs(date.timeIntervalSince(now))
		var seconds = interval.isFinite ? Int(min(interval, 1e15)) : 0

		// Without seconds, round a countdown up to the next whole minute. Otherwise the
		// whole last minute would read 00 00 00, as if the countdown were already over.
		if !settings.showSeconds && !hasPassed {
			seconds = (seconds + 59) / 60 * 60
		}

		return .counting(days: seconds / 86_400, hours: seconds % 86_400 / 3_600, minutes: seconds % 3_600 / 60, seconds: seconds % 60)
	}
}
