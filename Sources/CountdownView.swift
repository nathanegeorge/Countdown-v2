//
//  CountdownView.swift
//  Countdown
//
//  Originally created by Sam Soffes on 8/6/15.
//  Ported to modern Swift in 2026.
//

import AppKit
import ScreenSaver

/// Draws whatever `CountdownDisplay` says to show, sized to fit the screen. Views and
/// state the check tool inspects are internal rather than private.
final class CountdownView: ScreenSaverView {

	// MARK: - Views

	let titleText = TextBlock()

	/// Shows either the "set your date" hint or the finished message.
	let messageText = TextBlock()

	let daysView = PlaceView(unit: "DAYS")
	let hoursView = PlaceView(unit: "HOURS")
	let minutesView = PlaceView(unit: "MINUTES")
	let secondsView = PlaceView(unit: "SECONDS")
	var placeViews: [PlaceView] { [daysView, hoursView, minutesView, secondsView] }

	private let placesView: NSStackView = {
		let view = NSStackView()
		view.translatesAutoresizingMaskIntoConstraints = false
		view.orientation = .horizontal
		view.alignment = .top
		return view
	}()

	/// Title, numbers and message stacked vertically. Hidden views take up no space.
	let contentView: NSStackView = {
		let view = NSStackView()
		view.translatesAutoresizingMaskIntoConstraints = false
		view.orientation = .vertical
		view.alignment = .centerX
		return view
	}()

	private(set) var centerXConstraint: NSLayoutConstraint?
	private(set) var centerYConstraint: NSLayoutConstraint?

	/// Widest the title and message may be, in points; longer text ends in "…". Set from the
	/// screen width in `updateFonts`. A fixed number rather than a share of this view's width,
	/// because Auto Layout would satisfy a share by making the view itself wider.
	private lazy var textWidthCaps = [titleText, messageText].map { $0.widthAnchor.constraint(lessThanOrEqualToConstant: 10_000) }

	private lazy var configurationWindowController = ConfigurationWindowController()


	// MARK: - State

	private let preferences = Preferences()
	private var settings = Settings()
	private(set) var backgroundColor: NSColor = .black

	/// What is on screen now. Nil until the first update after loading settings.
	private var display: CountdownDisplay?

	/// When drifting started. Reset each time drift turns on, so it eases out from the center.
	private var driftStart = Date()

	/// The widest and tallest everything may be, as a share of the screen. The rest is room
	/// for the drift (up to 4% each way across and 5% up and down).
	private let maxContentFraction: CGFloat = 0.9


	// MARK: - Initializers

	override init?(frame: NSRect, isPreview: Bool) {
		super.init(frame: frame, isPreview: isPreview)
		initialize()
	}

	required init?(coder: NSCoder) {
		super.init(coder: coder)
		initialize()
	}

	deinit {
		NotificationCenter.default.removeObserver(self)
		DistributedNotificationCenter.default().removeObserver(self)
	}


	// MARK: - NSView

	override func draw(_ rect: NSRect) {
		backgroundColor.setFill()
		bounds.fill()
	}

	override func setFrameSize(_ newSize: NSSize) {
		super.setFrameSize(newSize)
		updateFonts()
	}


	// MARK: - ScreenSaverView

	override func animateOneFrame() {
		updateContent()
		updateDrift()
	}

	override var hasConfigureSheet: Bool {
		return true
	}

	override var configureSheet: NSWindow? {
		configurationWindowController.loadValues()
		return configurationWindowController.window
	}


	// MARK: - Setup

	private func initialize() {
		placeViews.forEach(placesView.addArrangedSubview)
		contentView.addArrangedSubview(titleText)
		contentView.addArrangedSubview(placesView)
		contentView.addArrangedSubview(messageText)
		addSubview(contentView)

		let centerX = contentView.centerXAnchor.constraint(equalTo: centerXAnchor)
		let centerY = contentView.centerYAnchor.constraint(equalTo: centerYAnchor)
		NSLayoutConstraint.activate([centerX, centerY] + textWidthCaps)
		centerXConstraint = centerX
		centerYConstraint = centerY

		loadSettings()

		NotificationCenter.default.addObserver(self, selector: #selector(preferencesDidChange), name: Preferences.didChangeNotification, object: nil)

		// Since macOS Sonoma, the system host process often keeps screen savers running
		// after you wake the Mac, so instances pile up and waste memory and CPU. Quitting
		// when the screen saver stops is the standard workaround. The preview in System
		// Settings is left alone.
		if !isPreview {
			DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenSaverWillStop), name: Notification.Name("com.apple.screensaver.willstop"), object: nil)
		}
	}

	private func loadSettings() {
		let wasDrifting = display != nil && settings.drift
		settings = preferences.load()
		if settings.drift && !wasDrifting {
			driftStart = Date()
		}

		backgroundColor = NSColor(hex: settings.backgroundColorHex)
		titleText.text = settings.title
		titleText.isHidden = settings.title.isEmpty

		let textColor = NSColor(hex: settings.textColorHex)
		titleText.textColor = textColor.withAlphaComponent(0.8)
		messageText.textColor = textColor
		placeViews.forEach { $0.setColor(textColor) }
		secondsView.isHidden = !settings.showSeconds

		// The numbers change once a second, so there is no need to redraw 30 times a
		// second like version 0.1.0 did. Drifting needs a few frames a second to look smooth.
		animationTimeInterval = settings.drift ? 1.0 / 15 : 0.25

		if !settings.drift {
			centerXConstraint?.constant = 0
			centerYConstraint?.constant = 0
		}

		display = nil
		updateContent()
		needsDisplay = true
	}

	@objc private func preferencesDidChange(_ notification: Notification) {
		loadSettings()
	}

	@objc private func screenSaverWillStop(_ notification: Notification) {
		exit(0)
	}


	// MARK: - Updating

	private func updateContent() {
		let newDisplay = CountdownDisplay.at(Date(), settings: settings)
		guard newDisplay != display else { return }
		let oldDisplay = display
		display = newDisplay

		switch newDisplay {
		case .needsDate:
			messageText.text = "Open Screen Saver Options to set your date."
		case .finished(let message):
			messageText.text = message
		case .counting(let days, let hours, let minutes, let seconds):
			daysView.setValue(days)
			hoursView.setValue(hours)
			minutesView.setValue(minutes)
			secondsView.setValue(seconds)
		}

		let isCounting: Bool
		if case .counting = newDisplay { isCounting = true } else { isCounting = false }
		placesView.isHidden = !isCounting
		messageText.isHidden = isCounting

		// Re-measure when what is shown changes, or when the day count gains or loses a
		// digit (999 → 1000), so everything still fits on screen.
		if case .counting(let oldDays, _, _, _)? = oldDisplay, case .counting(let days, _, _, _) = newDisplay,
		   String(oldDays).count == String(days).count {
			return
		}
		updateFonts()
	}

	/// Moves the content along a slow, wandering path so nothing sits in one place for long.
	private func updateDrift() {
		guard settings.drift else { return }

		// Both offsets are 0 when drifting starts, so the content begins exactly centered
		// and eases away from there instead of jumping.
		let elapsed = Date().timeIntervalSince(driftStart)
		let x = sin(elapsed * 2 * .pi / 97) * bounds.width * 0.04
		let y = sin(elapsed * 2 * .pi / 71) * bounds.height * 0.05
		centerXConstraint?.constant = x
		centerYConstraint?.constant = y
	}

	/// Sizes all text relative to the screen. If a title or message with several lines makes
	/// everything taller than the screen allows, shrinks it all by just enough to fit.
	private func updateFonts() {
		guard bounds.width > 0, bounds.height > 0 else { return }

		let maxHeight = bounds.height * maxContentFraction
		var scale: CGFloat = 1
		// Font sizes are rounded to whole points, so a second or third pass may be needed.
		for _ in 0..<4 {
			applyFonts(scale: scale)
			let height = contentView.fittingSize.height
			if height <= maxHeight { return }
			scale *= maxHeight / height
		}
	}

	/// Sets every font for the screen size, times `scale`.
	private func applyFonts(scale: CGFloat) {
		// Sizes follow the screen width, except on very wide screens (wider than 2:1, such
		// as 32:9 ultra-wides), where width-based text would be taller than the screen.
		let width = min(bounds.width, bounds.height * 2) * scale
		let maxTextWidth = bounds.width * maxContentFraction
		textWidthCaps.forEach { $0.constant = maxTextWidth }

		// With seconds hidden there are only three columns, so they can be bigger.
		let numberSize = round(width / (settings.showSeconds ? 8 : 6.5))
		applyPlaceSizes(number: numberSize, unit: floor(width / 38), spacing: floor(width * 0.05))

		// A long day count (1000+ days) makes the row wider. If it no longer fits in the
		// space left after drifting, shrink the whole row by just enough to fit.
		let rowWidth = placesView.fittingSize.width
		if rowWidth > maxTextWidth {
			let rowScale = maxTextWidth / rowWidth
			applyPlaceSizes(number: floor(numberSize * rowScale), unit: floor(width / 38 * rowScale), spacing: floor(width * 0.05 * rowScale))
		}

		contentView.spacing = floor(width * 0.02)
		titleText.font = fittingFont(for: titleText, size: width / 22, weight: .light, maxWidth: maxTextWidth)

		let isFinished: Bool
		if case .finished? = display { isFinished = true } else { isFinished = false }
		messageText.font = fittingFont(for: messageText, size: width / (isFinished ? 14 : 30), weight: isFinished ? .ultraLight : .thin, maxWidth: maxTextWidth)
	}

	/// The system font at `size`, shrunk (down to half) so every line of `block` fits in
	/// `maxWidth`. A line still too long after that is cut off with "…".
	private func fittingFont(for block: TextBlock, size: CGFloat, weight: NSFont.Weight, maxWidth: CGFloat) -> NSFont {
		var pointSize = max(4, floor(size))
		let smallest = max(4, floor(size / 2))
		while true {
			let font = NSFont.systemFont(ofSize: pointSize, weight: weight)
			block.font = font
			if block.widestLineWidth <= maxWidth || pointSize <= smallest {
				return font
			}
			pointSize = max(smallest, floor(pointSize * 0.95))
		}
	}

	private func applyPlaceSizes(number: CGFloat, unit: CGFloat, spacing: CGFloat) {
		let numberFont = NSFont.monospacedDigitSystemFont(ofSize: max(4, number), weight: .ultraLight)
		let unitFont = NSFont.systemFont(ofSize: max(4, unit), weight: .thin)
		for place in placeViews {
			place.textLabel.font = numberFont
			place.detailTextLabel.font = unitFont
		}
		placesView.spacing = spacing
	}
}
