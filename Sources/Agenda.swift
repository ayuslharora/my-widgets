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
        let store = EKEventStore(), now = Date.now
        let found = store.events(matching: store.predicateForEvents(withStart: now, end: now.addingTimeInterval(30 * 86400), calendars: chosen(calendar, store))).filter { $0.endDate > now }
        // An event that is in two calendars, such as an invitation, shows once.
        var seen = Set<String>()
        let once = found.sorted { $0.startDate < $1.startDate }.filter { seen.insert("\($0.title ?? "")\($0.startDate.timeIntervalSince1970)").inserted }
        return Agenda(items: once.prefix(12).map { Item(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, allDay: $0.isAllDay, color: Color(cgColor: $0.calendar.cgColor)) })
    }
}

/// A train line. The next three events are its stops, and the train gets closer to the first one all week.
struct AgendaView: View {
    let a: Agenda, now: Date, on: Bool
    struct Stop { let name: String, more: Int, item: Agenda.Item }
    /// Events that start together share a stop.
    private var stops: [Stop] {
        var out: [[Agenda.Item]] = []
        for i in a.items where i.end > now { if let last = out.last?.first, last.start == i.start { out[out.count - 1].append(i) } else { out.append([i]) } }
        return out.prefix(3).map { Stop(name: $0[0].title, more: $0.count - 1, item: $0[0]) }
    }
    private func day(_ i: Agenda.Item) -> String {
        let c = Calendar.current, time = i.start.formatted(date: .omitted, time: .shortened)
        if c.isDate(i.start, inSameDayAs: now) { return i.allDay ? "Today" : time }
        if c.isDate(i.start, inSameDayAs: now.addingTimeInterval(86400)) { return "Tomorrow" }
        return i.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
    private func wait(_ i: Agenda.Item) -> String {
        let c = Calendar.current, days = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: i.start)).day ?? 0
        if i.start <= now { return "Now" }
        if days > 1 || i.allDay { return days == 1 ? "1 day" : "\(days) days" }
        return length(max(1, Int(i.start.timeIntervalSince(now) / 60)))
    }
    var body: some View {
        let stops = stops
        if !a.allowed { Empty(title: "Calendar is off", line: "Open My Widgets and allow Calendar.") }
        else if let next = stops.first {
            // Half the way is the last day, so the train still moves when the event is near.
            let left = max(next.item.start.timeIntervalSince(now), 0) / 86400, near = left <= 1 ? 1 - left / 2 : max(0.5 - (left - 1) / 12, 0)
            VStack(alignment: .leading, spacing: 0) {
                Text(wait(next.item)).font(figure(30, .semibold)).foregroundStyle(orange)
                Text((next.item.start <= now ? "" : "until ") + next.name + (next.more > 0 ? " and \(next.more) more" : "")).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                Spacer(minLength: 0)
                GeometryReader { g in
                    let w = g.size.width, first = w * 0.34, xs = [first, w * 0.6, w * 0.94], rail = 21.0, train = 4 + (first - 52) * near
                    // Sleepers under one rail.
                    Path { p in for x in stride(from: 3.0, to: w, by: 9) { p.addRect(CGRect(x: x, y: rail + 2, width: 3, height: 4)) } }.fill(.white.opacity(0.18))
                    Capsule().fill(.white.opacity(0.4)).frame(width: w, height: 2.5).position(x: w / 2, y: rail + 1)
                    ForEach(stops.indices, id: \.self) { i in
                        ZStack {
                            if i == 0 { Circle().stroke(AngularGradient(colors: [orange.opacity(0), orange], center: .center), lineWidth: 1.5).frame(width: 21, height: 21).spin(4, on) }
                            Circle().fill(Color(white: 0.12)).frame(width: 13, height: 13)
                            Circle().strokeBorder(i == 0 ? orange : stops[i].item.color, lineWidth: 3).frame(width: 13, height: 13)
                        }.position(x: xs[i], y: rail + 1)
                    }
                    Train(on: on).frame(width: 46, height: 22).position(x: train + 23, y: rail - 11)
                }.frame(height: 32)
                GeometryReader { g in
                    ForEach(stops.indices, id: \.self) { i in
                        VStack(alignment: i == 2 ? .trailing : .center, spacing: 0) {
                            // The first stop has its name at the top already.
                            if i > 0 { HStack(spacing: 3) { Text(stops[i].name); if stops[i].more > 0 { Text("+\(stops[i].more)").foregroundStyle(soft).fixedSize() } }.font(.system(size: 11, weight: .semibold)) }
                            Text(day(stops[i].item)).font(.system(size: i == 0 ? 11 : 10, weight: i == 0 ? .semibold : .regular)).foregroundStyle(i == 0 ? orange : soft)
                        }.lineLimit(1).frame(width: g.size.width * [0.24, 0.27, 0.255][i], height: 26, alignment: i == 2 ? .topTrailing : .top)
                        .position(x: g.size.width * [0.34, 0.6, 0.8725][i], y: 13)
                    }
                }.frame(height: 26)
            }.lineLimit(1)
        } else { Empty(title: "Nothing coming up", line: "The next 30 days are clear.") }
    }
}
struct Train: View {
    let on: Bool
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Its headlight shines ahead.
            Path { p in p.move(to: CGPoint(x: 43, y: 12)); p.addLine(to: CGPoint(x: 66, y: 6)); p.addLine(to: CGPoint(x: 66, y: 20)); p.closeSubpath() }
                .fill(LinearGradient(colors: [yellow.opacity(0.55), .clear], startPoint: UnitPoint(x: 0.9, y: 0.5), endPoint: UnitPoint(x: 1.45, y: 0.5)))
            UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 3, bottomTrailingRadius: 4, topTrailingRadius: 11).fill(lit(mint, 0.75)).frame(width: 44, height: 17).offset(y: -3)
            HStack(spacing: 3) { ForEach(0..<4) { _ in RoundedRectangle(cornerRadius: 1.5).fill(Color(red: 1, green: 0.93, blue: 0.7)).frame(width: 6, height: 6) } }.offset(x: 5, y: -10)
            Rectangle().fill(.black.opacity(0.25)).frame(width: 42, height: 1.5).offset(x: 1, y: -6)
            ForEach([7.0, 15, 30, 38], id: \.self) { x in
                Circle().fill(Color(white: 0.85)).overlay(Rectangle().fill(.black).frame(width: 1.2, height: 5)).frame(width: 5, height: 5).spin(1.2, on).offset(x: x - 2.5)
            }
        }.frame(width: 46, height: 22, alignment: .bottomLeading)
    }
}
