import SwiftUI
import EventKit
import UserNotifications

struct Panel:View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    @AppStorage("sounds") var sounds = false
    @State var page:Page
    @State var draft = Settings()
    @State var command = ""
    @State var output = "help · today · next · prev · refresh · tasks · settings · theme"
    @State var consoleColor:Color?
    @State var rain = false
    var s:Skin {store.skin}
    var body:some View {
        VStack {
            HStack {Text(page.rawValue).bold();Spacer();Button("[ Закрыть ]"){dismiss()} }
                .padding(.vertical,16)
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    switch page {
                    case .setup: setup
                    case .style: style
                    case .tasks,.makeup: Organizer(kind:page.rawValue)
                    case .campus: campus
                    case .dino: Runner()
                    case .help:
                        Text("Как поставить виджет?").bold()
                        Text("Сохраните расширение Timetable при установке. Добавьте OpenSchedule через меню виджетов и отдельно укажите группу и факультет. Для ФЭ выберите 2.")
                        Text("Как увидеть изменения?").bold()
                        Text("Потяните расписание вниз для обновления. История сохраняется на телефоне. Частоту фоновых обновлений выбирает iOS.")
                        Text("Как добавить задачу?").bold()
                        Text("Нажмите на пару для создания задачи, заметки или события календаря. Для изменения срока откройте «Задачи».")
                        Text("Как отключить тему?").bold()
                        Text("Нажмите § или ⌘ и выберите Shhware. Оформление виджета меняется в его параметрах.")
                    case .history:
                        if store.saved.history.isEmpty { Text("Изменений пока нет") }
                        ForEach(Array(store.saved.history.enumerated()),id:\.offset) { _,line in Text(line);Divider() }
                    case .terminal:
                        if rain {
                            TimelineView(.periodic(from:.now,by:0.18)) { _ in
                                Text((0..<9).map { _ in String((0..<28).map { _ in "01アイウエオ".randomElement()! }) }.joined(separator:"\n"))
                                    .font(.system(size:12,design:.monospaced)).foregroundStyle(.green)
                            }
                        }
                        Text(output).textSelection(.enabled).foregroundStyle(consoleColor ?? s.fg)
                        TextField("> команда",text:$command).textInputAutocapitalization(.never).autocorrectionDisabled().onSubmit(run)
                        Button("[ Выполнить ]",action:run)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,30)
            }
        }.padding(.horizontal,18).font(s.font(14)).foregroundStyle(s.fg).tint(s.accent).buttonStyle(.plain)
        .background(Paper(skin:s,art:store.config.art).ignoresSafeArea())
        .onAppear {draft = store.config}
    }
    func run() {
        let value = command.split(separator:" ",maxSplits:1).dropFirst().first.map(String.init) ?? ""
        switch command.lowercased().split(separator:" ").first.map(String.init) ?? "" {
        case "exit": dismiss()
        case "clear":output = ""
        case "q":rain = false;output = ""
        case "cmatrix":rain = true;output = "q — выход"
        case "echo":output = value
        case "whoami":output = "student"
        case "uname":output = "Darwin · iOS "+UIDevice.current.systemVersion
        case "fastfetch":output = UIDevice.current.model+" · "+UIDevice.current.systemVersion+"\n"+s.rawValue+" · "+store.source.group
        case "fortune":output = ["The cat has occupied /dev/null.","There is no place like /home.","It works on my machine."].randomElement()!
        case "ls":output = "schedule  tasks  makeups  themes"
        case "pwd":output = "/home/student"
        case "sudo":output = "student is not in the sudoers file."
        case "color":consoleColor = ["green":Color.green,"white":.white,"cyan":.cyan,"pink":.pink,"amber":.orange][value]
        case "reset":consoleColor = nil;rain = false
        case "makeup":page = .makeup
        case "free":page = .campus
        case "cowsay":output = "< "+value+" >\n   \\   ^__^\n    \\  (oo)\\_______"
        case "vim":output = ":q!"
        case "tomorrow":store.select(Date().plus(1));dismiss()
        case "schedule":output = Cache.read(store.source,Date())?.on(Date()).map{$0.time+" "+$0.title}.joined(separator:"\n") ?? "Нет данных"
        case "ping":
            output = "…"
            Task {
                let start = Date()
                do { _ = try await Network.data(Network.base+"group");output = "\(Int(Date().timeIntervalSince(start)*1000)) ms" }
                catch {output = error.localizedDescription}
            }
        case "today":store.select(Date());dismiss()
        case "next":store.select(store.selected.plus(1));dismiss()
        case "prev":store.select(store.selected.plus(-1));dismiss()
        case "refresh":Task {await store.refresh()};dismiss()
        case "tasks":page = .tasks
        case "settings": page = .setup
        case "theme": page = .style
        default:output = "schedule · today · tomorrow · next · prev · refresh · tasks · makeup · free · settings · theme · fastfetch · uname · whoami · pwd · ls · ping · echo · cowsay · fortune · vim · color · reset · cmatrix · q · clear · exit"
        }
        command = ""
    }
    func lead(_ title:String,_ value:Binding<Int>) -> some View {
        HStack {
            Text(title);Spacer()
            Picker(title,selection:value) {
                ForEach([0,5,10,15,20,30,45,60,120,1440],id:\.self) {n in Text(n == 0 ? "Выкл." : "За \(n) мин").tag(n)}
            }.labelsHidden()
        }
    }
    var setup:some View {
        Group {
            Picker("Источник",selection:$draft.source.kind) {
                ForEach(["РГРТУ","Политех","JSON"],id:\.self){Text($0)}
            }.pickerStyle(.segmented)
            if draft.source.kind == "РГРТУ" {
                Picker("Факультет",selection:$draft.source.faculty) {
                    ForEach([1,2,3,4,5,10,11],id:\.self) { n in
                        Text([1:"ФРТ",2:"ФЭ",3:"ФАИТУ",4:"ФВТ",5:"ИЭФ",10:"ОА",11:"ИДО"][n] ?? "").tag(n)
                    }
                }
            }
            if draft.source.kind == "JSON" {
                TextField("https://…/{group}/{week}",text:$draft.source.template).textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            TextField("Номер группы",text:$draft.source.group).autocorrectionDisabled().padding(12).border(s.fg.opacity(0.5))
            Toggle("Преподаватели",isOn:$draft.teachers)
            Divider()
            Text("Уведомления").bold()
            lead("Пары",$draft.lead)
            lead("Задачи",$draft.tasks)
            lead("Отработки",$draft.makeups)
            Toggle("Изменения расписания",isOn:$draft.changes)
            Button("[ Пробное уведомление ]") {
                Task {
                    do {
                        let center = UNUserNotificationCenter.current()
                        guard try await center.requestAuthorization(options:[.alert,.sound]) else {
                            store.reminderStatus = "Разрешите уведомления в Настройках iPhone"
                            return
                        }
                        let content = UNMutableNotificationContent()
                        content.title = "OpenSchedule"
                        content.body = "Проверка напоминаний"
                        content.sound = .default
                        try await center.add(UNNotificationRequest(identifier:"test",content:content,trigger:UNTimeIntervalNotificationTrigger(timeInterval:10,repeats:false)))
                        store.reminderStatus = "Сверните приложение. Проверка через 10 секунд."
                    } catch { store.reminderStatus = error.localizedDescription }
                }
            }
            Text(store.reminderStatus).font(s.font(12))
            Button {
                draft.source.group = draft.source.group.trimmingCharacters(in:.whitespacesAndNewlines)
                store.saved.config = draft
                store.visible = Cache.read(draft.source,store.selected)
                let enabled = draft.changes || draft.lead + draft.tasks + draft.makeups > 0
                Task {
                    await store.reminders(request:enabled)
                    await store.refresh()
                }
                dismiss()
            } label: {Text("[ Сохранить ]").bold().frame(maxWidth:.infinity).padding(14).background(s.panel)}
            .disabled(draft.source.group.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            Text("Для виджета задайте группу отдельно. Зажмите виджет на экране «Домой» и выберите «Изменить виджет». Время — московское.").font(s.font(12))
        }
    }
    var style:some View {
        Group {
            Toggle("Фон",isOn:$store.saved.config.art)
            Toggle("Центрировать пары",isOn:$store.saved.config.center)
            Picker("Оформление",selection:$store.saved.config.frame) {
                ForEach(["Линии","Карточки","Рамки","Орнамент"],id:\.self) {Text($0)}
            }.pickerStyle(.segmented)
            Text("Заливка карточек · \(Int(store.config.opacity*100))%")
            Slider(value:$store.saved.config.opacity,in:0...1)
            Picker("Питомец",selection:$store.saved.config.cat) {
                ForEach(pets.indices,id:\.self) { n in Text(pets[n].0).tag(n) }
            }
            Personalize()
            Toggle("Звук питомца",isOn:$sounds)
            if store.config.cat != 0 {Pet(number:store.config.cat)}
            ForEach(Skin.allCases,id:\.self) { skin in
                Button {store.saved.config.skin = skin} label:{
                    VStack {
                        if skin == .mac {Stripe()}
                        HStack {
                            Text(skin.rawValue).font(skin.font(16)).bold()
                            Spacer()
                            Text(skin == s ? "[ ✓ ]" : "08:10").foregroundStyle(skin.accent)
                        }
                    }.padding(16).foregroundStyle(skin.fg).background(Paper(skin:skin)).border(s.fg.opacity(0.35))
                }
            }
            if s == .custom { CustomColors() }
        }
    }
    var campus:some View { Campus() }
}
struct CustomColors:View {
    @AppStorage("paper") var paper = 0
    @AppStorage("ink") var ink = 0x9DEACA
    @EnvironmentObject var store:Store
    var body:some View {
        VStack {
            ForEach([0x11131E,0x211428,0x0B261F,0x242424],id:\.self) { c in
                Button {paper = c;store.objectWillChange.send()} label:{Text("Фон").frame(maxWidth:.infinity).padding(8).background(Color(rgb:c))}
            }
            ForEach([0x9DEACA,0xFFA8BD,0xB49AFF,0xFFCE84],id:\.self) { c in
                Button("Акцент"){ink = c;store.objectWillChange.send()}.foregroundStyle(Color(rgb:c))
            }
        }
    }
}
struct Organizer:View {
    @EnvironmentObject var store:Store
    let kind:String
    @State var entry = EntryItem()
    var body:some View {
        TextField("Предмет или название",text:$entry.title).padding(10).border(.secondary)
        TextField("Заметка, аудитория или ссылка",text:$entry.note,axis:.vertical)
        DatePicker("Срок",selection:$entry.date)
        Button("[ Сохранить ]") {
            entry.kind = kind
            store.saved.entries.removeAll {$0.id == entry.id}
            store.saved.entries.append(entry)
            entry = EntryItem()
            Task {await store.reminders()}
        }.disabled(entry.title.isEmpty)
        ForEach(store.saved.entries.filter{$0.kind == kind}.sorted{$0.date < $1.date}) { e in
            Divider()
            Button {
                if let i = store.saved.entries.firstIndex(where:{$0.id == e.id}) {store.saved.entries[i].done.toggle()}
                Task {await store.reminders()}
            } label:{Text((e.done ? "[✓] " : "[ ] ")+e.title).strikethrough(e.done).bold()}
            Text(e.date.fmt("d MMM HH:mm")+" · "+e.note).textSelection(.enabled)
            HStack {
                Button("[ Изменить ]"){entry = e}
                Spacer()
                Button("[ Удалить ]"){
                    store.saved.entries.removeAll{$0.id == e.id}
                    Task {await store.reminders()}
                }
            }
        }
    }
}
struct LessonInfo:View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    let lesson:Lesson
    @State var note = ""
    @State var status = ""
    let calendar = EKEventStore()
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Button("[ Закрыть ]"){dismiss()}
                Text(lesson.title).bold().font(store.skin.font(20))
                Text(lesson.start.fmt("dd.MM")+" · "+lesson.time+" · "+lesson.details)
                Text(lesson.teacher+" "+lesson.note).textSelection(.enabled)
                ForEach(lesson.links.keys.sorted(),id:\.self) { key in
                    if let u = URL(string:lesson.links[key]!) { Link("↗ "+key,destination:u) }
                }
                TextField("Материалы и заметки",text:$note,axis:.vertical).padding(10).border(.secondary)
                    .onChange(of:note) { _,n in store.saved.notes[lesson.id] = n }
                Materials(lesson:lesson)
                Button("[ Добавить в календарь ]") {Task {await export()}}
                ForEach(["Задачи","Отработки"],id:\.self) { kind in
                    Button("[ + "+kind+" ]") {
                        store.saved.entries.append(EntryItem(kind:kind,title:lesson.title,note:note,date:lesson.start))
                        status = "Добавлено · "+kind
                        Task {await store.reminders()}
                    }
                }
                Text(status)
            }.frame(maxWidth:.infinity,alignment:.leading).padding()
        }.font(store.skin.font(15)).foregroundStyle(store.skin.fg).tint(store.skin.accent).background(store.skin.bg.ignoresSafeArea())
            .onAppear {note = store.saved.notes[lesson.id] ?? ""}
    }
    @MainActor func export() async {
        do {
            guard try await calendar.requestWriteOnlyAccessToEvents() else {status = "Доступ к календарю закрыт";return}
            let e = EKEvent(eventStore:calendar)
            e.calendar = calendar.defaultCalendarForNewEvents
            e.title = lesson.title
            e.location = lesson.room
            e.notes = lesson.teacher+"\n"+note
            e.startDate = lesson.start
            e.endDate = lesson.end
            try calendar.save(e,span:.thisEvent)
            status = "Пара добавлена в календарь"
        } catch { status = error.localizedDescription }
    }
}
