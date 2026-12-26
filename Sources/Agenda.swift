import EventKit
import SwiftUI
import WidgetKit

/// Coming events from any calendar on this Mac: Google and others are there once their account is added to macOS.
struct Agenda {
    struct Item { let title: String, start: Date, end: Date, allDay: Bool, color: Color }
    var items = [Item(title: "Design review", start: .now.addingTimeInterval(9900), end: .now.addingTimeInterval(13500), allDay: false, color: orange),
                 Item(title: "Dinner with family", start: .now.addingTimeInterval(20400), end: .now.addingTimeInterval(24000), allDay: false, color: mint),
                 Item(title: "Send the report", start: .now.addingTimeInterval(100800), end: .now.addingTimeInterval(104400), allDay: false, color: violet)]
    var allowed = true
    static func load(_ calendar: String?) -> Agenda {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return Agenda(items: [], allowed: false) }
        let store = EKEventStore(), now = Date.now, one = calendar.flatMap { id in store.calendars(for: .event).first { $0.calendarIdentifier == id } }
        let found = store.events(matching: store.predicateForEvents(withStart: now, end: now.addingTimeInterval(30 * 86400), calendars: one.map { [$0] })).filter { $0.endDate > now }
        // An event that is in two calendars, such as an invitation, shows once.
        var seen = Set<String>()
        let once = found.sorted { $0.startDate < $1.startDate }.filter { seen.insert("\($0.title ?? "")\($0.startDate.timeIntervalSince1970)").inserted }
        return Agenda(items: once.prefix(8).map { Item(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, allDay: $0.isAllDay, color: Color(cgColor: $0.calendar.cgColor)) })
    }
}

/// A departures board.
struct AgendaView: View {
    let a: Agenda, now: Date, on: Bool
    private func day(_ d: Date) -> String {
        let c = Calendar.current
        return c.isDate(d, inSameDayAs: now) ? "Today" : c.isDate(d, inSameDayAs: now.addingTimeInterval(86400)) ? "Tomorrow" : d.formatted(.dateTime.weekday(.abbreviated).day())
    }
    private func wait(_ i: Agenda.Item) -> String {
        if i.start <= now { return "Now" }
        let m = Int(i.start.timeIntervalSince(now) / 60)
        return m < 1440 ? length(max(1, m)) : "\(Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: now), to: Calendar.current.startOfDay(for: i.start)).day ?? 1)d"
    }
    var body: some View {
        let next = Array(a.items.filter { $0.end > now }.prefix(3))
        if !a.allowed { Empty(title: "Calendar is off", line: "Open My Widgets and allow Calendar.") }
        else if next.isEmpty { Empty(title: "Nothing coming up", line: "The next 30 days are clear.") }
        else {
            VStack(spacing: 5) {
                ForEach(Array(next.enumerated()), id: \.offset) { n, i in
                    HStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 2).fill(i.color).frame(width: 4, height: 26)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(i.title).font(.system(size: 13, weight: .semibold))
                            Text(i.allDay ? "\(day(i.start)), all day" : "\(day(i.start)), \(i.start.formatted(date: .omitted, time: .shortened))").font(.system(size: 11)).foregroundStyle(soft)
                        }
                        Spacer(minLength: 6)
                        if n == 0 { Comet(color: orange, seconds: 3, on: on) }
                        Text(wait(i)).font(figure(16, .bold)).monospacedDigit().foregroundStyle(n == 0 ? orange : .white).fixedSize()
                            .padding(.horizontal, 9).frame(height: 27)
                            // The seam of a split-flap tile.
                            .background { RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.45)).overlay { Rectangle().fill(.white.opacity(0.13)).frame(height: 1) } }
                    }.lineLimit(1).padding(.leading, 9).padding(.trailing, 6).frame(maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(n == 0 ? 0.13 : 0.07)))
                }
                if next.count < 3 { ForEach(next.count..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 9).fill(.white.opacity(0.04)).frame(maxHeight: .infinity) } }
            }
        }
    }
}
#if INTERNSHIPS
/// Puts internship deadlines, tests and interviews in the calendar chosen in the app.
/// Each event carries its own link, so it is found again and moved when the date changes. Nothing is ever deleted.
enum Marker {
    static func link(_ a: Application) -> URL {
        let key = "\(a.company)|\(a.role)|\(a.dueKind ?? "")".lowercased()
        return URL(string: "mywidgets://internship/" + Data(key.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "=", with: ""))!
    }
    /// How many events were added or changed, or nil when it can't write.
    @discardableResult static func mark(_ apps: [Application], in id: String?) -> Int? {
        guard let id, EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
        let store = EKEventStore(), day = 86400.0
        guard let calendar = store.calendar(withIdentifier: id), calendar.allowsContentModifications else { return nil }
        let old = store.events(matching: store.predicateForEvents(withStart: .now.addingTimeInterval(-60 * day), end: .now.addingTimeInterval(365 * day), calendars: [calendar]))
        var changed = 0
        for a in apps where a.isDeadline || a.isEvent {
            guard let due = a.dueAt else { continue }
            let link = link(a), e = old.first { $0.url == link } ?? EKEvent(eventStore: store)
            let title = "\(a.task), \(a.title)", allDay = !a.dueHasTime
            // A deadline fills the half hour before it. A test or interview gets an hour.
            let start = allDay ? Calendar.current.startOfDay(for: due) : a.isEvent ? due : due.addingTimeInterval(-1800), end = allDay ? start : a.isEvent ? due.addingTimeInterval(3600) : due
            if e.url == link, e.title == title, e.isAllDay == allDay, abs(e.startDate.timeIntervalSince(start)) < 60 { continue }
            e.calendar = calendar; e.url = link; e.title = title; e.isAllDay = allDay; e.startDate = start; e.endDate = end
            if (try? store.save(e, span: .thisEvent, commit: false)) != nil { changed += 1 }
        }
        guard changed > 0 else { return 0 }
        return (try? store.commit()) == nil ? nil : changed
    }
}
#endif
