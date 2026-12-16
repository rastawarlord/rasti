//
//  IntervalFormatter.swift
//  Rasti
//
//  Turns a wait time into the short label on a rating button:
//  "< 1m", "10m", "3h", "4d", "1.2mo", "1.5y".
//
//  Why a dedicated formatter instead of DateComponentsFormatter?
//  * Its output is locale- and style-dependent ("4 days", "4d" and "4 d" all
//    differ across OS versions). Button labels need one compact form.
//  * Pure arithmetic, so the labels are unit-testable and identical on every
//    device.
//  * Rounding is explicit: the label shows the nearest unit and never hides
//    that a card is due soon.
//

import Foundation

enum IntervalFormatter {
    static func label(seconds: Double) -> String {
        // Anything under a minute, plus NaN, reads as "< 1m".
        guard seconds.isFinite, seconds >= 60 else { return "< 1m" }

        let minutes = seconds / 60
        if minutes < 60 {
            return "\(Int(minutes.rounded()))m"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(Int(hours.rounded()))h"
        }
        let days = hours / 24
        if days < 30 {
            return "\(Int(days.rounded()))d"
        }
        if days < 365 {
            return "\(oneDecimal(days / 30))mo"
        }
        return "\(oneDecimal(days / 365))y"
    }

    /// "2" for 2.0, "1.2" for 1.23.
    static func oneDecimal(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded.rounded() == rounded {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }
}
