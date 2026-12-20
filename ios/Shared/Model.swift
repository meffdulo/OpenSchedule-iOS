import Foundation

let moscow: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Moscow")!
    c.firstWeekday = 2
    return c
}()
extension Date {
    var day: Date { moscow.startOfDay(for: self) }
    var weekdayIndex: Int { (moscow.component(.weekday, from: self) + 5) % 7 }
    var monday: Date { day.plus(-weekdayIndex) }
    func plus(_ n: Int) -> Date { moscow.date(byAdding: .day, value: n, to: self)! }
    func fmt(_ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.timeZone = moscow.timeZone
        f.dateFormat = format
        return f.string(from: self)
    }
    var key: String { fmt("yyyy-MM-dd") }
}
struct Problem: LocalizedError {
    let errorDescription: String?
    init(_ s: String) { errorDescription = s }
}
struct Source: Codable, Equatable {
    var kind = "РГРТУ"
    var group = ""
    var faculty = 2
    var template = ""
    var key: String { [kind, group, String(faculty), template].joined(separator: "|") }
}
struct Lesson: Codable, Equatable, Identifiable {
    var start, end: Date
    var title: String
    var type = "", room = "", teacher = "", note = ""
    var links: [String:String] = [:]
    var id: String { "\(start.timeIntervalSince1970)|\(title)|\(room)|\(teacher)" }
    var time: String { start.fmt("HH:mm") + "–" + end.fmt("HH:mm") }
    var details: String { [type, room].filter { !$0.isEmpty }.joined(separator: " / ") }
    func active(_ at: Date) -> Bool { start <= at && at < end }
    static func interval(_ raw: String, _ date: Date) throws -> (Date, Date) {
        let parts = raw.replacingOccurrences(of: ".", with: ":").split(whereSeparator: { "-–—".contains($0) })
        func parse(_ s: Substring) throws -> Date {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ":")
            guard t.count == 2, let h = Int(t[0]), let m = Int(t[1]), (0..<24).contains(h), (0..<60).contains(m) else { throw Problem("Неверное время") }
            return date.day.addingTimeInterval(Double(h*3600 + m*60))
        }
        guard parts.count == 2 else { throw Problem("Нет времени окончания пары") }
        let a = try parse(parts[0]), b = try parse(parts[1])
        guard b > a else { throw Problem("Проверьте время пары") }
        return (a,b)
    }
}
struct Week: Codable {
    var monday: Date
    var parity = ""
    var items = [Lesson]()
    var fetched = Date()
    var url = ""
    func on(_ d: Date) -> [Lesson] { items.filter { $0.start.day == d.day }.sorted { $0.start < $1.start } }
}
struct EntryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind = "Задачи"
    var title = "", note = ""
    var date = Date().addingTimeInterval(3600)
    var done = false
}
struct Cache {
    static func read(_ s: Source, _ d: Date) -> Week? {
        guard let data = UserDefaults.standard.data(forKey: s.key + d.monday.key) else { return nil }
        return try? JSONDecoder().decode(Week.self, from: data)
    }
    static func save(_ w: Week, _ s: Source) {
        UserDefaults.standard.set(try? JSONEncoder().encode(w), forKey: s.key + w.monday.key)
    }
}
func lessonType(_ raw: String) -> String {
    switch raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
    case "лек.", "л", "лек", "lecture": return "Лекция"
    case "лаб.", "лаб", "lab": return "Лабораторная"
    case "упр.", "пр.", "пз", "пр", "practice": return "Практика"
    case "credit", "зач.", "зачет", "зачёт", "диф. зач.": return "Зачёт"
    default: return raw
    }
}

enum DayState:Equatable {
    case unavailable, empty, finished, lessons
    static func state(_ week:Week?,_ at:Date) -> DayState {
        guard let week, week.monday == at.monday else {return .unavailable}
        let list = week.on(at)
        if list.isEmpty {return .empty}
        return list.contains{$0.end > at} ? .lessons : .finished
    }
}
