import Foundation
import SwiftSoup

final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}
enum Network {
    static let base = "https://rasp.rsreu.ru/schedule-frame/"
    static let sheet = "https://docs.google.com/spreadsheets/d/1J-MYMkLkA6PrxT-OAyjCfzQcs7h7xhfp2OpIKwDej9Q/"
    static func data(_ raw: String, limit: Int = 2097152, redirects: Bool = false) async throws -> Data {
        guard let url = URL(string:raw), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil, url.fragment == nil else { throw Problem("Нужна корректная ссылка HTTPS") }
        var req = URLRequest(url:url, cachePolicy:.reloadIgnoringLocalCacheData, timeoutInterval:15)
        req.setValue("OpenSchedule/1.3 (iOS)", forHTTPHeaderField:"User-Agent")
        let (bytes,response) = try await URLSession.shared.bytes(for:req, delegate:redirects ? nil : NoRedirect())
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw Problem("Источник не вернул расписание") }
        var result = Data()
        for try await byte in bytes {
            guard result.count < limit else { throw Problem("Слишком большой файл расписания") }
            result.append(byte)
        }
        return result
    }
    static func html(_ url: String) async throws -> Document {
        let d = try await data(url)
        return try SwiftSoup.parse(String(decoding:d,as:UTF8.self))
    }
    static func load(_ source: Source, _ date: Date) async throws -> Week {
        let w = date.monday
        guard !source.group.isEmpty else { throw Problem("Укажите группу") }
        switch source.kind {
        case "Политех":
            let bytes = try await data(sheet+"export?format=xlsx",limit:16777216,redirects:true)
            return try Workbook.parse(bytes,source.group,w)
        case "JSON":
            let t = source.template
            guard t.contains("{group}"), t.contains("{week}"), t.count <= 2048 else { throw Problem("В URL нужны {group} и {week}") }
            let url = t.replacingOccurrences(of:"{group}",with:source.group.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "").replacingOccurrences(of:"{week}",with:w.key)
            let bytes = try await data(url,limit:1048576)
            return try custom(bytes,source.group,w,url)
        default:
            let catalog = try await html(base+"group")
            let options = try catalog.select("div[name=group]").first()?.attr(":options") ?? ""
            let groups = try JSONSerialization.jsonObject(with: Data(options.utf8)) as? [[String:Any]] ?? []
            let matches = groups.filter { ($0["label"] as? String)?.trimmingCharacters(in:.whitespacesAndNewlines).lowercased() == source.group.lowercased() }
            guard matches.count == 1, let id = matches.first?["value"] as? Int, id > 0 else { throw Problem("Проверьте номер группы") }
            let url = base+"group?faculty=\(source.faculty)&group=\(id)&date=\(w.key)"
            let doc = try await html(url)
            guard try doc.select("div[name=group]").first()?.attr(":value") == String(id),
                  try doc.select("select[name=faculty] option[selected]").first()?.attr("value") == String(source.faculty)
            else { throw Problem("Факультет и группа не совпадают") }
            return try table(doc,w,url)
        }
    }
    static func table(_ doc: Document,_ w: Date,_ url: String) throws -> Week {
        let date = try doc.select("select[name=date] option[selected]").first()
        guard try date?.attr("value") == w.key else { throw Problem("Неделя не опубликована") }
        let label = try date?.text() ?? ""
        var result = Week(monday:w,parity:label.contains("числ.") ? "Числитель" : label.contains("знам.") ? "Знаменатель" : "",url:url)
        let rows = try doc.select("table.table-vertical-borders tr").array()
        guard let header = rows.first else { throw Problem("Расписание ещё не опубликовано") }
        let columns = header.children().array()
        guard (7...8).contains(columns.count), try columns[0].text() == "Время" else { throw Problem("Изменился формат таблицы") }
        for (i,c) in columns.dropFirst().enumerated() {
            guard try c.select("span").first()?.text() == w.plus(i).fmt("d MMMM") else { throw Problem("Даты не совпадают") }
        }
        for row in rows.dropFirst() {
            let cells = row.children().array()
            guard cells.count == columns.count else { throw Problem("Неполная строка расписания") }
            let time = try cells[0].children().array().map { try $0.text() }.joined(separator:"–")
            for (day,cell) in cells.dropFirst().enumerated() {
                let (a,b) = try Lesson.interval(time,w.plus(day))
                var parts = [(Lesson,String)]()
                for part in cell.children().array() where part.tagName() == "div" {
                    let rawTitle = part.ownText().replacingOccurrences(of:"\u{00a0}",with:" ").replacingOccurrences(of:#"[,;\s]*(ауд\.|гр\.|группы?:)?\s*$"#,with:"",options:.regularExpression).trimmingCharacters(in:CharacterSet(charactersIn:" ,"))
                    var words = rawTitle.components(separatedBy:",").map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }.filter { !$0.isEmpty }
                    var subgroup = ""
                    if let last = words.last, last.range(of:#"^п\.г\.\s*\d+$"#,options:.regularExpression) != nil {
                        subgroup = String(last.filter { $0.isNumber })
                        words.removeLast()
                    }
                    var seen = Set<String>()
                    let title = words.filter {seen.insert($0).inserted}.joined(separator:", ")
                    guard !title.isEmpty else { throw Problem("Пустое название пары") }
                    let type = try part.select(".schedule-lesson-type-badge").text()
                    var l = Lesson(start:a,end:b,title:title,type:lessonType(type))
                    for link in try part.select("a[href]").array() {
                        let href = try link.attr("href"), name = try link.text()
                        guard let u = URL(string:href,relativeTo:URL(string:base))?.absoluteURL, u.host == "rasp.rsreu.ru", u.scheme == "https" else {continue}
                        if href.contains("lecturer=") { l.teacher += (l.teacher.isEmpty ? "" : ", ") + name }
                        if href.contains("classroom=") { l.room += (l.room.isEmpty ? "" : ", ") + name }
                        l.links[name] = u.absoluteString
                    }
                    if try part.select(".badge-distance").first() != nil { l.note = "Дистанционно" }
                    parts.append((l,subgroup))
                }
                while !parts.isEmpty {
                    var merged = parts[0].0
                    let same = parts.filter { $0.0.title == merged.title && $0.0.type == merged.type && $0.0.note == merged.note }
                    parts.removeAll { $0.0.title == merged.title && $0.0.type == merged.type && $0.0.note == merged.note }
                    func joined(_ key: KeyPath<Lesson,String>) -> String {
                        var values = [String]()
                        for p in same {
                            let name = p.0[keyPath:key]
                            if !name.isEmpty && !values.contains(name) { values.append(name) }
                        }
                        return values.map { v in
                            let ids = same.filter { $0.0[keyPath:key] == v }.map { $0.1 }.filter { !$0.isEmpty }
                            return values.count > 1 && !ids.isEmpty ? v+" ("+ids.joined(separator:",")+")" : v
                        }.joined(separator:" / ")
                    }
                    merged.room = joined(\.room)
                    merged.teacher = joined(\.teacher)
                    for p in same {merged.links.merge(p.0.links) {old,_ in old}}
                    result.items.append(merged)
                }
            }
        }
        result.items.sort { $0.start < $1.start }
        return result
    }
    static func custom(_ data: Data,_ group: String,_ w: Date,_ url: String) throws -> Week {
        struct Row: Decodable { let time,title:String; let type,rooms,teachers,note:String? }
        struct Response: Decodable { let version:Int; let group,week:String; let days:[[Row]]; let parity:String? }
        let r = try JSONDecoder().decode(Response.self,from:data)
        guard r.version == 1, r.group == group, r.week == w.key, r.days.count == 7, ["","NUMERATOR","DENOMINATOR"].contains(r.parity ?? "") else { throw Problem("Проверьте версию, группу и дату JSON") }
        var result = Week(monday:w,parity:r.parity == "NUMERATOR" ? "Числитель" : r.parity == "DENOMINATOR" ? "Знаменатель" : "",url:url)
        for (i,day) in r.days.enumerated() {
            guard day.count <= 100 else { throw Problem("Более 100 пар за день") }
            for row in day {
                guard !row.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, [row.title,row.type,row.rooms,row.teachers,row.note].allSatisfy({ ($0?.count ?? 0) <= 1000 }) else { throw Problem("Некорректная пара") }
                let (a,b) = try Lesson.interval(row.time,w.plus(i))
                result.items.append(Lesson(start:a,end:b,title:row.title,type:lessonType(row.type ?? ""),room:row.rooms ?? "",teacher:row.teachers ?? "",note:row.note ?? ""))
            }
        }
        result.items.sort { $0.start < $1.start }
        return result
    }
}
