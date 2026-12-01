//
//  TextBlock.swift
//  Countdown
//

import AppKit

/// Centered lines of text, one `Label` per line, all in the same font and color. A line
/// too wide for the block ends in "…".
final class TextBlock: NSStackView {

	private(set) var lines: [Label] = []

	/// The text, with "\n" between lines.
	var text = "" {
		didSet {
			guard text != oldValue else { return }
			let strings = text.isEmpty ? [] : text.components(separatedBy: "\n")
			while lines.count < strings.count {
				let label = Label()
				label.font = font
				label.textColor = textColor
				// Let the block's width cap squeeze a long line, so it ends in "…".
				label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
				addArrangedSubview(label)
				lines.append(label)
			}
			while lines.count > strings.count {
				lines.removeLast().removeFromSuperview()
			}
			zip(lines, strings).forEach { $0.stringValue = $1 }
		}
	}

	var font: NSFont? {
		didSet { lines.forEach { $0.font = font } }
	}

	var textColor: NSColor = .white {
		didSet { lines.forEach { $0.textColor = textColor } }
	}

	/// The width of the widest line at the current font, before any "…".
	var widestLineWidth: CGFloat {
		return lines.map(\.intrinsicContentSize.width).max() ?? 0
	}

	init() {
		super.init(frame: .zero)
		translatesAutoresizingMaskIntoConstraints = false
		orientation = .vertical
		alignment = .centerX
		spacing = 0
	}

	required init?(coder: NSCoder) {
		fatalError("init(coder:) has not been implemented")
	}
}
