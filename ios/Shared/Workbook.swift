import Foundation
import ZIPFoundation
import SwiftSoup

enum Workbook {
    static func parse(_ data:Data,_ group:String,_ w:Date) throws -> Week {
        let zip = try Archive(data:data,accessMode:.read)
        var budget = 48*1024*1024
        func xml(_ path:String) throws -> Document {
            guard let entry = zip[path], entry.uncompressedSize <= UInt64(budget) else { throw Problem("Проверьте файл таблицы") }
            var buffer = Data()
            _ = try zip.extract(entry) { part in
                budget -= part.count
                guard budget >= 0 else { throw Problem("Слишком большая таблица") }
                buffer.append(part)
            }
            guard let s = String(data:buffer,encoding:.utf8), !s.contains("<!DOCTYPE"), !s.contains("<!ENTITY") else { throw Problem("Некорректный XML") }
            return try SwiftSoup.parse(s,"",Parser.xmlParser())
        }
        let sheets = try xml("xl/workbook.xml").select("sheet").array().filter {
            try $0.attr("name").split(separator:" ").first?.lowercased() == group.lowercased()
        }
        guard sheets.count == 1 else { throw Problem("Проверьте группу Политеха") }
        let key = try sheets[0].attr("r:id")
        let relations = try xml("xl/_rels/workbook.xml.rels").select("Relationship").array()
        guard let target = try relations.first(where:{try $0.attr("Id") == key})?.attr("Target") else { throw Problem("Лист не найден") }
        let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/"+target
        let sheet = try xml(path)
        var strings = [String]()
        if zip["xl/sharedStrings.xml"] != nil {
            strings = try xml("xl/sharedStrings.xml").select("si").array().map {try $0.select("t").text()}
        }
        let styles = try xml("xl/styles.xml")
        let colors = try styles.select("fills fill").array().map { try ($0.select("fgColor").first()?.attr("rgb") ?? "").suffix(6).uppercased() }
        let fills = try styles.select("cellXfs xf").array().map {try Int($0.attr("fillId")) ?? 0}
        var cells = [String:String](), color = [String:String](), last = 0
        for c in try sheet.select("c").array() {
            let ref = try c.attr("r"), raw = try c.select("v").text(), kind = try c.attr("t")
            last = max(last,Int(ref.drop(while:{$0.isLetter})) ?? 0)
            var v = raw
            if kind == "s", let index = Int(raw), strings.indices.contains(index) { v = strings[index] }
            if kind == "inlineStr" { v = try c.select("t").text() }
            cells[ref] = v.trimmingCharacters(in:.whitespacesAndNewlines)
            if let i = try Int(c.attr("s")), fills.indices.contains(i), colors.indices.contains(fills[i]) { color[ref] = colors[fills[i]] }
        }
        func value(_ col:String,_ row:Int) -> String { cells[col+String(row)] ?? "" }
        guard (7...5000).contains(last), let legend = (6...last).first(where:{ value("C",$0).lowercased().contains("числитель") && value("D",$0).lowercased().contains("знаменатель") }), value("C",3).contains(w.fmt("yyyy")) else { throw Problem("Нет учебного года в таблице") }
        let label = w.fmt("dd.MM")+"-"+w.plus(6).fmt("dd.MM")
        let top = (legend...last).contains {value("C",$0) == label}
        let bottom = (legend...last).contains {value("D",$0) == label}
        guard top != bottom else { throw Problem("Нет недели в таблице") }
        var result = Week(monday:w,parity:top ? "Числитель" : "Знаменатель",url:Network.sheet+"htmlview")
        let names = ["Понедельник","Вторник","Среда","Четверг","Пятница","Суббота","Воскресенье"]
        var day:Int?, time = "", slot = -3
        for row in 6..<legend {
            let name = value("A",row)
            if name == "д/н" { day = nil }
            if let index = names.firstIndex(of:name) { day = index; time = "" }
            guard let d = day else {continue}
            if !value("B",row).isEmpty { time = value("B",row); slot = row }
            let title = value("D",row), note = value("C",row)
            if title.isEmpty && note.isEmpty { continue }
            let shade = color[(title.isEmpty ? "C" : "D")+String(row)] ?? ""
            guard ["DEEAF6","BDD6EE","","FFFFFF","F2F2F2"].contains(shade), row-slot <= 1 else {throw Problem("Изменился формат таблицы")}
            if ["DEEAF6","BDD6EE"].contains(shade) != bottom {continue}
            let (a,b) = try Lesson.interval(time,w.plus(d))
            result.items.append(Lesson(start:a,end:b,title:title.isEmpty ? "Проверьте изменения" : title,type:lessonType(value("G",row)),room:value("F",row),teacher:value("E",row),note:note))
        }
        return result
    }
}
