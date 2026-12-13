import Foundation

enum WidgetCities {
    static let initial = ["America/New_York", "Europe/London"]

    static func valid(_ ids: [String]) -> Bool {
        (2...4).contains(ids.count) && Set(ids).count == ids.count
            && ids.allSatisfy { TimeZone.knownTimeZoneIdentifiers.contains($0) }
    }

    static func name(_ id: String) -> String {
        String(id.split(separator: "/").last!).replacingOccurrences(of: "_", with: " ")
    }

    static func dayOffset(at date: Date, zone: TimeZone, local: Calendar) -> Int {
        var remote = local
        remote.timeZone = zone
        let components = remote.dateComponents([.year, .month, .day], from: date)
        return local.dateComponents([.day], from: local.startOfDay(for: date), to: local.date(from: components)!).day!
    }
}

struct WidgetMilestone: Equatable, Sendable {
    let title: String
    let date: Date

    init(title: String, date: Date) {
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.date = date
    }

    init?(record: String, calendar: Calendar) {
        let parts = record.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        let fields = parts[0].split(separator: "-")
        guard fields.count == 3, let year = Int(fields[0]), let month = Int(fields[1]), let day = Int(fields[2]),
            let date = calendar.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        self.init(title: String(parts[1]), date: date)
        guard !title.isEmpty, self.record(calendar: calendar) == record else { return nil }
    }

    func record(calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d:", parts.year!, parts.month!, parts.day!) + title
    }

    func days(from today: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: date)).day!
    }

    func badge(from today: Date, calendar: Calendar) -> String {
        let count = days(from: today, calendar: calendar)
        if count == 0 { return "D-Day" }
        return count > 0 ? "D−\(count)" : "D+\(-count)"
    }

    static func valid(_ records: [String], calendar: Calendar) -> Bool {
        records.count <= 12 && Set(records).count == records.count
            && records.allSatisfy { WidgetMilestone(record: $0, calendar: calendar) != nil }
    }
}
