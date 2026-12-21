import SwiftUI
import WidgetKit
import AppIntents

struct ShiftDay:AppIntent {
    static var title:LocalizedStringResource = "Переключить день"
    static var isDiscoverable:Bool = false
    @Parameter(title:"Группа") var group:String
    @Parameter(title:"Шаг") var step:Int
    init() {}
    init(_ group:String,_ step:Int) {self.group = group;self.step = step}
    static func offset(_ group:String) -> Int {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey:"base."+group) == Date().key else {return 0}
        return defaults.integer(forKey:"offset."+group)
    }
    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults.standard
        let n = step == 0 ? 0 : max(-14,min(14,Self.offset(group)+step))
        defaults.set(Date().key,forKey:"base."+group)
        defaults.set(n,forKey:"offset."+group)
        WidgetCenter.shared.reloadTimelines(ofKind:"timetable")
        return .result()
    }
}
struct Options: WidgetConfigurationIntent {
    static var title:LocalizedStringResource = "Расписание"
    static var description = IntentDescription("Настройте группу независимо от приложения. Для Политеха укажите 0 в поле факультета.")
    @Parameter(title:"Группа") var group:String?
    @Parameter(title:"Факультет РГРТУ (ФРТ 1, ФЭ 2, ФАИТУ 3, ФВТ 4, ИЭФ 5, ОА 10, ИДО 11)",default:2) var faculty:Int
    @Parameter(title:"Тема",default:Skin.shh) var theme:Skin
    @Parameter(title:"Свой URL JSON с {group} и {week}") var template:String?
    @Parameter(title:"Показывать фон",default:true) var art:Bool
}
struct Snapshot: TimelineEntry {
    var date:Date
    var theme:Skin
    var group:String
    var today:[Lesson]
    var status = ""
    var art = true
    var state:DayState = .lessons
    var offset = 0
}
struct Provider: AppIntentTimelineProvider {
    func placeholder(in context:Context) -> Snapshot {
        let d = Date()
        return Snapshot(date:d,theme:.shh,group:"Пример",today:[Lesson(start:d.addingTimeInterval(-900),end:d.addingTimeInterval(3600),title:"Физика",type:"Лекция",room:"358")])
    }
    func snapshot(for configuration:Options,in context:Context) async -> Snapshot {
        if context.isPreview { return placeholder(in:context) }
        return await timeline(for:configuration,in:context).entries[0]
    }
    func timeline(for c:Options,in context:Context) async -> Timeline<Snapshot> {
        let group = (c.group ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
        let url = c.template ?? ""
        let source = Source(kind: !url.isEmpty ? "JSON" : c.faculty == 0 ? "Политех" : "РГРТУ",group:group,faculty:c.faculty,template:url)
        let offset = context.family == .systemLarge ? ShiftDay.offset(group) : 0
        return await makeTimetable(source:source,theme:c.theme,art:c.art,offset:offset)
    }
}

private func makeTimetable(source:Source,theme:Skin,art:Bool,offset:Int = 0) async -> Timeline<Snapshot> {
        let d = Date(), group = source.group
        let lookup = d.plus(offset)
        var week = Cache.read(source,lookup)
        var status = ""
        if group.isEmpty { status = "Зажмите виджет → Изменить виджет → Группа" }
        else if week == nil || d.timeIntervalSince(week!.fetched) > 900 {
            do {
                let latest = try await Network.load(source,lookup)
                Cache.save(latest,source)
                week = latest
            } catch { status = week == nil ? "Нет данных · проверьте группу и сеть" : "Кэш " + (week?.fetched.fmt("HH:mm") ?? "") }
        }
        if offset != 0 {
            let item = Snapshot(date:d,theme:theme,group:group,today:week?.on(lookup) ?? [],status:status,art:art,state:DayState.state(week,lookup),offset:offset)
            return Timeline(entries:[item],policy:.after(min(d.day.plus(1),d.addingTimeInterval(1800))))
        }
        let rows = week?.items ?? []
        var dates = Set(rows.flatMap {[$0.start,$0.end]}.filter {$0 > d && $0 < d.day.plus(3)} + [d])
        for n in 1...2 where d.plus(n).monday == d.monday {dates.insert(d.day.plus(n))}
        let entries = dates.sorted().map { t in
            Snapshot(date:t,theme:theme,group:group,today:week?.on(t) ?? [],status:status,art:art,state:DayState.state(week,t))
        }
        return Timeline(entries:entries,policy:.after(min(d.day.plus(1),d.addingTimeInterval(1800))))
}
struct ScheduleFace:View {
    @Environment(\.widgetFamily) var family
    let entry:Snapshot
    var body:some View {
        let s = entry.theme
        let full = family == .systemLarge
        let small = family == .systemSmall
        let upcoming = entry.today.filter {$0.end > entry.date}
        let rows = full ? Array(entry.today.prefix(6)) : Array(upcoming.prefix(small ? 1 : 2))
        VStack(alignment:.leading,spacing:4) {
            if s == .mac { Stripe() }
            HStack {
                if full && !entry.group.isEmpty {
                    Button(intent:ShiftDay(entry.group,-1)) {Text("[‹]").padding(3)}.buttonStyle(.plain)
                    Button(intent:ShiftDay(entry.group,0)) {Text("Сегодня").padding(3)}.buttonStyle(.plain)
                    Button(intent:ShiftDay(entry.group,1)) {Text("[›]").padding(3)}.buttonStyle(.plain)
                }
                Text(entry.date.plus(entry.offset).fmt("EE, d MMM")).bold()
                Spacer()
                Text(entry.group).foregroundStyle(s.accent)
            }.font(s.font(12)).lineLimit(1)
            if !entry.status.isEmpty { Text(entry.status).font(s.font(11)) }
            if rows.isEmpty && entry.state != .unavailable { Text(entry.state == .empty ? "Пар нет" : "Пары закончились").font(s.font(14)) }
            ForEach(Array(rows.enumerated()),id:\.offset) { _, l in
                let current = l.active(entry.date)
                VStack(alignment:.leading,spacing:1) {
                    HStack {
                        Text(l.time).foregroundStyle(s.tint(l))
                        if !small { Text(l.room).lineLimit(1) }
                        Spacer(minLength:0)
                        if !small && entry.offset == 0 && (current || l.id == upcoming.first?.id) {
                            Text(current ? "до конца" : "через")
                            Text(current ? l.end : l.start,style:.timer).monospacedDigit().frame(width:65)
                        }
                    }.font(s.font(11))
                    Text(l.title).font(s.font(13)).bold().lineLimit(small ? 3 : 1).strikethrough(l.end <= entry.date)
                    if small { Text(l.room).font(s.font(12)).lineLimit(1); Text(current ? l.end : l.start,style:.timer).font(s.font(12)) }
                    if current { ProgressView(timerInterval:l.start...l.end,countsDown:false).labelsHidden().tint(s.accent) }
                }.padding(3).background {
                    if s == .glass { GlassSurface(opacity:0.25,highlighted:current) }
                    else { current ? s.panel : Color.clear }
                }
            }
            if full && entry.today.count > rows.count { Text("Ещё \(entry.today.count-rows.count) в приложении").font(.caption2) }
            Spacer(minLength:0)
        }.foregroundStyle(s.fg).containerBackground(for:.widget) {Paper(skin:s,art:entry.art).overlay { Ornament(skin:s) }}
    }
}
struct Timetable:Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind:"timetable", intent:Options.self, provider:Provider()) { entry in
            ScheduleFace(entry:entry)
        }.configurationDisplayName("OpenSchedule").description("Ближайшие пары или расписание на день").supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
    }
}

// A simple widget registration that does not require the App Intents configuration UI.
private struct QuickProvider: TimelineProvider {
    let source = Source(group:"620",faculty:2)
    func placeholder(in context:Context) -> Snapshot {
        let now = Date()
        return Snapshot(date:now,theme:.glass,group:source.group,
                        today:[Lesson(start:now,end:now.addingTimeInterval(5400),title:"Физика",type:"Лекция",room:"358")])
    }
    func getSnapshot(in context:Context,completion:@escaping (Snapshot)->Void) {
        if context.isPreview { completion(placeholder(in:context)); return }
        Task { completion(await makeTimetable(source:source,theme:.glass,art:true).entries[0]) }
    }
    func getTimeline(in context:Context,completion:@escaping (Timeline<Snapshot>)->Void) {
        Task { completion(await makeTimetable(source:source,theme:.glass,art:true)) }
    }
}

private struct QuickTimetable: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"timetable-quick-620",provider:QuickProvider()) { entry in
            ScheduleFace(entry:entry)
        }.configurationDisplayName("РГРТУ · 620")
            .description("Быстрое расписание группы 620 без настройки")
            .supportedFamilies([.systemSmall,.systemMedium])
    }
}

@main struct OpenScheduleWidgets: WidgetBundle {
    var body: some Widget {
        Timetable()
        QuickTimetable()
    }
}
