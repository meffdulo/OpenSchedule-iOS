import Foundation
import SwiftSoup
let w = moscow.date(from:DateComponents(year:2026,month:12,day:14))!
let columns = (0..<6).map { "<th><span>\(14+$0) декабря</span></th>" }.joined()
let html = """
<select name="date"><option value="2026-12-14" selected>14.12.2026, знам.</option></select>
<table class="table-vertical-borders"><tr><th>Время</th>\(columns)</tr>
<tr><td><div>08:10</div><div>09:45</div></td>
<td><div><span class="schedule-lesson-type-badge"><i></i>Лек.</span>Физика,<br><a href="/schedule-frame/lecturer?lecturer=26">Преподаватель</a>, ауд. <a href="/schedule-frame/classroom?classroom=103">358&nbsp;C</a></div></td>
<td></td><td></td><td></td><td></td><td></td></tr></table>
"""
let doc = try SwiftSoup.parse(html)
let week = try Network.table(doc,w,"")
precondition(week.items.count == 1 && week.parity == "Знаменатель")
let item = week.items[0]
precondition(item.title == "Физика" && item.type == "Лекция" && item.room.contains("358") && item.teacher == "Преподаватель")
precondition(item.time == "08:10–09:45" && item.links.count == 2)
precondition((try? Network.table(doc,w.plus(7),"")) == nil)
let json = Data(#"{"version":1,"week":"2026-12-14","group":"test","days":[[],[{"title":"Test","time":"11:40-13:15"}],[],[],[],[],[]]}"#.utf8)
let custom = try Network.custom(json,"test",w,"")
precondition(custom.on(w.plus(1)).count == 1)
precondition((try? Network.custom(json,"another",w,"")) == nil)
print("Timetable HTML and JSON fixtures passed")

let splitRows = """
<div><span class="schedule-lesson-type-badge">Упр.</span>Язык, Язык, п.г.&nbsp;1,<br> ауд. <a href="/schedule-frame/classroom?classroom=1">300</a></div>
<div><span class="schedule-lesson-type-badge">Упр.</span>Язык, Язык, п.г.&nbsp;2,<br> ауд. <a href="/schedule-frame/classroom?classroom=2">301</a></div>
"""
let split = try SwiftSoup.parse(html.replacingOccurrences(of:"<td></td>",with:"<td>"+splitRows+"</td>"))
let second = try Network.table(split,w,"").on(w.plus(1))
precondition(second.count == 1 && second[0].title == "Язык" && second[0].type == "Практика")
precondition(second[0].room == "300 (1) / 301 (2)")
print("Subgroup merge and practice type passed")
