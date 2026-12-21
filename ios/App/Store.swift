import SwiftUI
import UserNotifications
import WidgetKit
import BackgroundTasks

struct ThemePreferences: Codable {
    var art: Bool
    var frame: String
    var pet: Int
}
struct Settings: Codable {
    var source = Source()
    var skin = Skin.shh
    var teachers = true, art = true, center = false, changes = false
    var lead = 0, tasks = 0, makeups = 0, cat = 1
    var opacity = 0.25
    var frame = "Линии"
    var themes: [String:ThemePreferences]?
    var applePetDefaultsVersion: Int?
}
struct Saved: Codable {
    var config = Settings()
    var entries:[EntryItem] = []
    var notes:[String:String] = [:]
    var history:[String] = []
    var contacts:[String:String] = [:]
}
@MainActor final class Store:ObservableObject {
    @Published var saved:Saved {
        didSet { if let bytes = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(bytes,forKey:"saved") } }
    }
    @Published var selected = Date().day
    @Published var visible:Week?
    @Published var message = ""
    @Published var reminderStatus = ""
    @Published var busy = false
    private var revision = 0
    private var reminderRevision = 0
    var config: Settings { saved.config }
    var skin:Skin { config.skin }
    var source:Source { config.source }
    func chooseTheme(_ theme: Skin) {
        guard theme != skin else { return }
        var config = saved.config
        var preferences = config.themes ?? [:]
        preferences[config.skin.rawValue] = ThemePreferences(art:config.art,frame:config.frame,pet:config.cat)
        let defaultPets: [Skin:Int] = [.soft:27,.uni:0,.lain:21,.eye:22,.night:23,.light:23,.kyo:25,
                                      .mac:29,.glass:30]
        let next = preferences[theme.rawValue] ?? ThemePreferences(
            art:true, frame:theme == .glass ? "Карточки" : theme.ornate ? "Орнамент" : "Линии", pet:defaultPets[theme] ?? 1)
        config.skin = theme
        config.art = next.art
        config.frame = next.frame
        config.cat = next.pet
        config.themes = preferences
        UserDefaults.standard.set(false,forKey:"myPet")
        saved.config = config
    }
    init() {
        saved = (try? JSONDecoder().decode(Saved.self,from:UserDefaults.standard.data(forKey:"saved") ?? Data())) ?? Saved()
        if saved.config.applePetDefaultsVersion == nil {
            if saved.config.skin == .mac && saved.config.cat == 1
                && !UserDefaults.standard.bool(forKey:"myPet") {
                saved.config.cat = 29
            }
            if saved.config.themes?[Skin.mac.rawValue]?.pet == 1 {
                saved.config.themes?[Skin.mac.rawValue]?.pet = 29
            }
            saved.config.applePetDefaultsVersion = 1
            if let data = try? JSONEncoder().encode(saved) {
                UserDefaults.standard.set(data,forKey:"saved")
            }
        }
        visible = Cache.read(source,selected)
        #if targetEnvironment(simulator) && DEBUG
        if let arg = ProcessInfo.processInfo.arguments.first(where: {$0.hasPrefix("preview=")}) {
            var demo = Saved()
            demo.config.source.group = "Демо"
            demo.config.skin = arg == "preview=mac" ? .mac : arg == "preview=glass" ? .glass : .shh
            demo.config.cat = demo.config.skin == .glass ? 30 : demo.config.skin == .mac ? 29 : 1
            if demo.config.skin == .glass { demo.config.frame = "Карточки" }
            saved = demo
            selected = Date().monday
            var w = Week(monday:selected,parity:"Знаменатель",url:Network.base+"group")
            for row in [("08:10–09:45","Иностранный язык","Практика","307 (1) / 316 (2)"),("09:55–11:30","Физика","Лекция","358 С"),("11:40–13:15","Информатика","Лабораторная","428")] {
                if let (a,b) = try? Lesson.interval(row.0,selected) {
                    w.items.append(Lesson(start:a,end:b,title:row.1,type:row.2,room:row.3))
                }
            }
            visible = w
        }
        #endif
    }
    func select(_ d: Date) {
        selected = d.day
        visible = Cache.read(source,d)
        message = ""
        if visible == nil { Task { await refresh() } }
    }
    func refresh(background:Bool = false) async {
        #if targetEnvironment(simulator) && DEBUG
        if ProcessInfo.processInfo.arguments.contains(where: {$0.hasPrefix("preview=")}) {return}
        #endif
        let s = source
        guard !s.group.isEmpty else {return}
        revision += 1
        let token = revision
        busy = true
        message = ""
        defer { if token == revision { busy = false } }
        let now = Date().monday
        let first = background ? now : selected.monday
        var targets = [first]
        if first != now { targets.append(now) }
        if !targets.contains(now.plus(7)) { targets.append(now.plus(7)) }
        for d in targets {
            do {
                let w = try await Network.load(s,d)
                guard token == revision, s == source, !Task.isCancelled else {return}
                if let old = Cache.read(s,d), old.items != w.items {
                    let added = w.items.filter { !old.items.contains($0) }
                    let removed = old.items.filter { !w.items.contains($0) }
                    let diff = (removed.map { "− "+$0.start.fmt("dd.MM HH:mm")+" "+$0.title+" "+$0.room } + added.map { "+ "+$0.start.fmt("dd.MM HH:mm")+" "+$0.title+" "+$0.room }).joined(separator:"\n")
                    if !diff.isEmpty {
                        saved.history.insert(Date().fmt("dd.MM HH:mm")+" · "+s.group+"\n"+diff,at:0)
                        saved.history = Array(saved.history.prefix(80))
                        if config.changes && d >= now {
                            let content = UNMutableNotificationContent()
                            content.title = "Расписание изменилось · "+s.group
                            content.body = String(diff.prefix(300))
                            content.sound = .default
                            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:UUID().uuidString,content:content,trigger:nil))
                        }
                    }
                }
                Cache.save(w,s)
                if d == selected.monday { visible = w }
            } catch {
                if d == selected.monday && token == revision { message = error.localizedDescription + (visible == nil ? "" : " · показан кэш") }
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        await reminders()
    }
    func reminders(request:Bool = false) async {
        let center = UNUserNotificationCenter.current()
        if request {
            do {
                guard try await center.requestAuthorization(options:[.alert,.sound,.badge]) else { reminderStatus = "Разрешите уведомления в Настройках iPhone";return }
            } catch { reminderStatus = error.localizedDescription;return }
        }
        let permission = await center.notificationSettings().authorizationStatus
        guard [.authorized,.provisional,.ephemeral].contains(permission) else {
            reminderStatus = permission == .denied ? "Уведомления отключены в iOS" : ""
            return
        }
        reminderRevision += 1
        let token = reminderRevision
        let now = Date()
        var queue:[(Date,String,String)] = []
        if config.lead > 0 {
            for d in [now,now.plus(7)] {
                for l in Cache.read(source,d)?.items ?? [] {
                    queue.append((l.start.addingTimeInterval(-Double(config.lead*60)),l.title,l.time+" · "+l.details))
                }
            }
        }
        for e in saved.entries where !e.done {
            let lead = e.kind == "Задачи" ? config.tasks : config.makeups
            if lead > 0 { queue.append((e.date.addingTimeInterval(-Double(lead*60)),e.title,e.kind+" · "+e.date.fmt("dd.MM HH:mm"))) }
        }
        let items = queue.filter{$0.0 > now}.sorted{$0.0 < $1.0}.prefix(60)
        let old = await center.pendingNotificationRequests()
        guard token == reminderRevision else {return}
        center.removePendingNotificationRequests(withIdentifiers:old.map(\.identifier).filter{$0.hasPrefix("schedule.")})
        do {
            for (index,item) in items.enumerated() {
                guard token == reminderRevision else {return}
                let notice = UNMutableNotificationContent()
                notice.title = item.1
                notice.body = item.2
                notice.sound = .default
                let parts = moscow.dateComponents([.timeZone,.year,.month,.day,.hour,.minute,.second],from:item.0)
                let trigger = UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
                try await center.add(UNNotificationRequest(identifier:"schedule.\(index)",content:notice,trigger:trigger))
            }
            reminderStatus = "Запланировано напоминаний: \(items.count)"
        } catch { reminderStatus = error.localizedDescription }
    }
    static let job = "org.meffdulo.OpenSchedule.refresh"
    func plan() {
        let req = BGAppRefreshTaskRequest(identifier:Self.job)
        req.earliestBeginDate = Date().addingTimeInterval(3600)
        try? BGTaskScheduler.shared.submit(req)
    }
}
