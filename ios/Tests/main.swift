import Foundation
let sunday = moscow.date(from: DateComponents(year: 2026, month: 12, day: 20))!
precondition(sunday.monday.key == "2026-12-14" && sunday.plus(1).monday.key == "2026-12-21")
let (a,b) = try Lesson.interval("8.10 – 09:45", sunday)
let item = Lesson(start:a, end:b, title:"Физика")
precondition(item.active(a) && !item.active(b) && item.time == "08:10–09:45")
precondition((try? Lesson.interval("09:00-08:00", sunday)) == nil)
precondition((try? Lesson.interval("25:10-27:00", sunday)) == nil)
let roundTrip = try JSONDecoder().decode(Week.self, from: JSONEncoder().encode(Week(monday:sunday.monday, items:[item])))
precondition(roundTrip.on(sunday) == [item] && roundTrip.on(sunday.plus(1)).isEmpty)
print("Calendar, Moscow time, cache and lesson boundaries passed")

precondition(DayState.state(nil,a) == .unavailable)
precondition(DayState.state(roundTrip,a.plus(1)) == .unavailable)
precondition(DayState.state(roundTrip,a.plus(-1)) == .empty)
precondition(DayState.state(roundTrip,a) == .lessons)
precondition(DayState.state(roundTrip,b) == .finished)
print("Offline, empty day and completed lesson checks passed")
