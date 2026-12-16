//
//  DailyQuota.swift
//  Rasti
//
//  Remaining allowance for a daily limit. `nil` means unlimited, which is a
//  first-class answer rather than a large number. The roadmap requires
//  unlimited daily caps, so "no cap" must never be represented by a sentinel
//  like Int.max that could overflow or be confused with a real value.
//

import Foundation

enum DailyQuota {
    /// How many more items may be started today. `nil` = no limit.
    static func remaining(limit: Int?, completedToday: Int) -> Int? {
        guard let limit else { return nil }
        return max(0, limit - max(0, completedToday))
    }
}
