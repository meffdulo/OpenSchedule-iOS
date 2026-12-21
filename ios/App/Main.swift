import SwiftUI
import BackgroundTasks
import AVFoundation

@main struct OpenScheduleApp:App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase
    var body:some Scene {
        WindowGroup {
            Home().environmentObject(store)
                .environment(\.timeZone,moscow.timeZone)
                .environment(\.locale,Locale(identifier:"ru_RU"))
        }
        .onChange(of:phase) { _,state in
            if state == .background { store.plan() }
            if state == .active { Task { await store.refresh() } }
        }
        .backgroundTask(.appRefresh(Store.job)) {
            await store.plan()
            await store.refresh(background:true)
        }
    }
}
enum Page:String,CaseIterable,Identifiable {
    case setup = "Настройки", tasks = "Задачи", makeup = "Отработки", campus = "Университет", history = "Изменения", style = "Оформление", widgets = "Виджеты", terminal = "Терминал", dino = "Dino", help = "Вопросы и ответы"
    var id:String { rawValue }
}
struct Home: View {
    @EnvironmentObject var store:Store
    @State var page:Page?
    @State var lesson:Lesson?
    @State var menu = false
    @State var previousDay = Date().day
    var s:Skin {store.skin}
    var body:some View {
        Group {
            if page == .style {
                AppearanceScreen { page = nil }
            } else {
                scheduleScreen
            }
        }
        .sheet(item: Binding(get:{ page == .style ? nil : page },set:{ page = $0 })) { p in
            Panel(page:p).environmentObject(store)
        }
        .sheet(item:$lesson) { l in LessonInfo(lesson:l).environmentObject(store) }
        .onAppear { if store.source.group.isEmpty {page = .setup} }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.didBecomeActiveNotification)) { _ in
            if store.selected == previousDay && previousDay != Date().day {store.select(Date())}
            previousDay = Date().day
        }
    }
    private var scheduleScreen: some View {
        VStack(spacing:0) {
            if s == .mac {Stripe()}
            HStack {
                Button {menu.toggle()} label:{ Image(systemName:menu ? "xmark" : "line.3.horizontal").frame(width:44,height:44) }.accessibilityLabel("Меню")
                Spacer()
                Button(store.source.kind == "РГРТУ" ? "Группы" : store.source.kind) {page = .setup}
                Spacer()
                Button {page = .style} label: {
                    Group {
                        if s == .glass { Image(systemName:"apple.logo").font(.system(size:23,weight:.medium)) }
                        else { Text(s == .mac ? "⌘" : "§").font(s.font(24)).bold() }
                    }.frame(width:44,height:44)
                }.accessibilityLabel("Оформление")
            }
            if menu {
                ScrollView(showsIndicators:false) {
                    ForEach(Page.allCases) { p in
                        Button {page = p;menu = false} label:{
                            HStack {Text("[ "+p.rawValue+" ]");Spacer();Text("›")}.padding(.vertical,13).contentShape(Rectangle())
                        }
                        rule
                    }
                }
            } else {
                ScrollView(showsIndicators:false) {
                    VStack(alignment:.leading,spacing:12) {
                        if store.config.cat > 0 { Pet(number:store.config.cat).frame(height:60) }
                        rule
                        HStack {
                            Text("Группа "+store.source.group)
                            Spacer()
                            Text(store.visible?.parity ?? "").font(s.font(12)).opacity(0.7)
                        }
                        calendar
                        rule
                        if !store.message.isEmpty { Text(store.message).foregroundStyle(s.accent).font(s.font(12)) }
                        if store.source.group.isEmpty {
                            Button("[ Выбрать группу ]") { page = .setup }.padding(.vertical)
                        } else if let week = store.visible {
                            TimelineView(.periodic(from:.now,by:30)) { tick in
                                rows(week.on(store.selected),tick.date)
                            }
                            Text("Обновлено "+week.fetched.fmt("dd.MM HH:mm")+" МСК").font(s.font(11)).opacity(0.65)
                        } else if store.busy {ProgressView().frame(maxWidth:.infinity)}
                    }.padding(.bottom,12)
                }.scrollClipDisabled(false)
                .refreshable {await store.refresh()}
                HStack {
                    Button(store.busy ? "[ … ]" : "[ Обновить ]") { Task {await store.refresh()} }.disabled(store.busy)
                    Spacer()
                    Button("[ Сегодня ]"){store.select(Date())}
                    Spacer()
                    if let u = store.visible.flatMap({URL(string:$0.url)}) {Link("[ Сайт ]",destination:u)}
                }.font(s.font(13)).padding(.vertical,14)
            }
        }
        .buttonStyle(.plain).padding(.horizontal,16).font(s.font(15)).foregroundStyle(s.fg).tint(s.accent)
        .background(Paper(skin:s,art:store.config.art).ignoresSafeArea())
        .preferredColorScheme(s.pale ? .light : .dark)
    }
    var rule:some View {Rectangle().fill(s.fg.opacity(0.24)).frame(height:1)}
    var calendar:some View {
        let w = store.selected.monday
        return VStack(spacing:8) {
            HStack {
                Button("[ < ]"){store.select(store.selected.plus(-7))}.frame(width:60,height:44)
                Spacer()
                Button {store.select(Date())} label:{
                    VStack {
                        Text(w.fmt("d MMM")+" – "+w.plus(6).fmt("d MMM"))
                        if w == Date().monday {Text("(Текущая неделя)").font(s.font(11))}
                    }
                }
                Spacer()
                Button("[ > ]"){store.select(store.selected.plus(7))}.frame(width:60,height:44)
            }
            HStack(spacing:0) {
                ForEach(0..<7,id:\.self) { i in
                    let d = w.plus(i)
                    let selected = store.selected == d
                    Button {store.select(d)} label:{
                        Text(d.fmt("EE\nd")).multilineTextAlignment(.center).frame(maxWidth:.infinity,minHeight:44)
                            .foregroundStyle(selected ? (s == .glass ? s.fg : s.bg) : s.fg)
                            .background {
                                if selected {
                                    if s == .glass { GlassSurface(opacity:0.7,highlighted:true) }
                                    else { s.fg }
                                }
                            }
                            .contentShape(Rectangle())
                    }
                }
            }
        }.font(s.font(13))
    }
    func rows(_ list:[Lesson],_ now:Date) -> some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {Text(store.selected.key);Spacer();Text("Пар: \(list.count)")}.opacity(0.65)
            if list.isEmpty { Text("На этот день пар нет").padding(.vertical) }
            if store.selected == now.day, let next = list.first(where:{$0.start > now}), !list.contains(where:{$0.active(now)}) {
                Text("До пары \(Int(ceil(next.start.timeIntervalSince(now)/60))) мин")
            }
            ForEach(Array(list.enumerated()),id:\.offset) { i,l in
                if i > 0 && l.start > list[i-1].end {
                    Text("Перерыв: \(Int(l.start.timeIntervalSince(list[i-1].end)/60)) мин").opacity(0.6)
                }
                LessonRow(l:l,index:i,now:now).contentShape(Rectangle())
                    .onTapGesture {lesson = l}.onLongPressGesture {lesson = l}
                rule
            }
        }.font(s.font(13))
    }
}
struct LessonRow:View {
    @EnvironmentObject var store:Store
    let l:Lesson
    let index:Int
    let now:Date
    var body:some View {
        let s = store.skin
        let config = store.config
        let ended = now >= l.end && now.day == l.start.day
        VStack(alignment:config.center ? .center : .leading,spacing:6) {
            Text(String(format:"%02d / ",index+1)+l.time).opacity(0.7).font(s.font(12))
            Text(l.title).font(s.font(17)).bold().strikethrough(ended)
            (Text(l.type).foregroundColor(s.tint(l)) + Text(l.room.isEmpty ? "" : " / "+l.room))
            if config.teachers && !l.teacher.isEmpty {Text(l.teacher).opacity(0.7)}
            if !l.note.isEmpty {Text(l.note).foregroundStyle(s.accent)}
            if let note = store.saved.notes[l.id], !note.isEmpty {Text(note).lineLimit(2)}
            if l.active(now) {
                let fraction = now.timeIntervalSince(l.start)/l.end.timeIntervalSince(l.start)
                ProgressView(value:fraction).tint(s.accent)
                Text("\(Int(fraction*100))% · ещё \(Int(ceil(l.end.timeIntervalSince(now)/60))) мин")
            }
        }.multilineTextAlignment(config.center ? .center : .leading)
            .frame(maxWidth:.infinity,alignment:config.center ? .center : .leading).padding(10)
            .background {
                if s == .glass && config.frame != "Линии" {
                    GlassSurface(opacity:config.opacity,highlighted:l.active(now))
                } else {
                    s.panel.opacity(l.active(now) ? 0.9 : config.frame == "Линии" ? 0 : config.opacity)
                }
            }
            .overlay(Rectangle().stroke(s != .glass && (config.frame == "Рамки" || config.frame == "Орнамент" || (s == .mac && config.frame != "Линии")) ? s.border : .clear).allowsHitTesting(false))
            .overlay {if config.frame == "Орнамент" {Ornament(skin:s).allowsHitTesting(false)}}
            .opacity(ended ? 0.55 : 1)
    }
}
struct Pet:View {
    let number:Int
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var jump = false
    @State var sound:AVAudioPlayer?
    @AppStorage("sounds") var sounds = false
    @AppStorage("myPet") var custom = false
    var body:some View {
        if custom, let pic = UIImage(contentsOfFile:personalURL(true).path) {
            Image(uiImage:pic).resizable().scaledToFit().frame(height:54).frame(maxWidth:.infinity)
        } else if pets.indices.contains(number), ["macintosh","glass_apple"].contains(pets[number].1) {
            AppleCompanion(key:pets[number].1)
        } else {
        TimelineView(.animation(minimumInterval:0.14,paused:reduce)) { t in
            if pets.indices.contains(number), let sheet = bundledArtwork("pet_"+pets[number].1)?.cgImage {
                let key = pets[number].1
                let width = number <= 6 ? 36 : key == "ash" ? 32 : key == "dino" ? sheet.width : sheet.height
                let height = key == "ash" ? 32 : sheet.height
                let index = reduce ? 0 : Int(t.date.timeIntervalSince1970*6)%(key == "ash" ? 4 : max(1,sheet.width/width))
                if let frame = sheet.cropping(to:CGRect(x:index*width,y:0,width:width,height:height)) {
                    Image(decorative:frame,scale:1).interpolation(.none).resizable().scaledToFit().frame(width:64,height:48)
                        .offset(y:jump ? -14 : 0).frame(maxWidth:.infinity)
                }
            }
        }.onTapGesture {
            if sounds && pets.indices.contains(number) {
                let key = pets[number].1
                let name = key == "ash" ? "cat_softpaw_meow" : key == "demon_1" ? "lilith_reaction" : "cat_meow"
                if let url = Bundle.main.url(forResource:name,withExtension:"mp3") {
                    sound = try? AVAudioPlayer(contentsOf:url)
                    sound?.play()
                }
            }
            withAnimation {jump = true}
            DispatchQueue.main.asyncAfter(deadline:.now()+0.2) { withAnimation {jump = false} }
        }
        }
    }
}
