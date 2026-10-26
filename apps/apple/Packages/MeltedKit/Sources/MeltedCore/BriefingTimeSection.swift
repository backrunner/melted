// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum BriefingTimeSection: String, CaseIterable, Sendable {
    case today = "今日", yesterday = "昨日", thisWeek = "本周", earlier = "更早"
    public static func groups(_ items: [Briefing], calendar: Calendar = .current, now: Date = .now) -> [(section: Self, items: [Briefing])] {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        var groups: [Self: [Briefing]] = [:]
        for item in items {
            let section: Self
            if calendar.isDate(item.updatedAt, inSameDayAs: now) { section = .today }
            else if calendar.isDate(item.updatedAt, inSameDayAs: yesterday) { section = .yesterday }
            else if calendar.isDate(item.updatedAt, equalTo: now, toGranularity: .weekOfYear) { section = .thisWeek }
            else { section = .earlier }
            groups[section, default: []].append(item)
        }
        return allCases.compactMap { section in groups[section].map { (section, $0) } }
    }
}
