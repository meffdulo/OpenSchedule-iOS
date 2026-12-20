import SwiftUI
import WebKit
import SwiftSoup

struct Catalog:View {
    @EnvironmentObject var store:Store
    @State var mode = "group"
    @State var options = [(String,String)]()
    @State var query = ""
    @State var status = ""
    @State var roomDate = Date()
    @State var checking = false
    @State var free = [String]()
    @State var checked = 0
    @State var failed = 0
    @State var target = ""
    @State var label = ""
    @State var week:Week?
    @State var day = Date().day
    @State var favorites:[String:String] = UserDefaults.standard.dictionary(forKey:"stars") as? [String:String] ?? [:]
    var body:some View {
        Picker("Поиск",selection:$mode) {
            Text("Группы").tag("group")
            Text("Преподаватели").tag("lecturer")
            Text("Аудитории").tag("classroom")
        }.pickerStyle(.segmented).task(id:mode) {await catalog()}
        if target.isEmpty {
            TextField("Поиск по названию",text:$query).padding(10).border(.secondary).autocorrectionDisabled()
            let filtered = options.filter {query.isEmpty || $0.1.localizedCaseInsensitiveContains(query)}
            let sorted = filtered.sorted {favorites[mode+$0.0] != nil && favorites[mode+$1.0] == nil}
            Text("Найдено: \(filtered.count)").font(.caption)
            if mode == "classroom" {
                DatePicker("Свободны на 90 мин с",selection:$roomDate)
                Button(checking ? "[ Остановить ]" : "[ Проверить первые 12 совпадений ]") {checking.toggle()}
                    .task(id:checking) {
                        if checking {await findFree(Array(sorted.prefix(12)))}
                    }
                if checked > 0 {
                    Text("Проверено: \(checked), нет данных: \(failed)")
                    Text("Свободны: "+(free.isEmpty ? "—" : free.joined(separator:", ")))
                }
            }
            LazyVStack(spacing:16) {
                ForEach(Array(sorted.prefix(100)),id:\.0) { item in
                    HStack {
                        Button(item.1){target = item.0;label = item.1}
                        Spacer()
                        Button(favorites[mode+item.0] == nil ? "☆" : "★"){
                            let key = mode+item.0
                            favorites[key] = favorites[key] == nil ? item.1 : nil
                            UserDefaults.standard.set(favorites,forKey:"stars")
                        }
                    }
                }
            }
        } else {
            Button("[ ‹ Все ]  "+label){target = "";week = nil;status = ""}
            DatePicker("Дата",selection:$day,displayedComponents:.date)
            if let week {
                let rows = week.on(day)
                if rows.isEmpty { Text("Нет пар") }
                ForEach(Array(rows.enumerated()),id:\.offset) { i,l in LessonRow(l:l,index:i,now:Date()) }
                if let u = URL(string:week.url) {Link("Открыть источник",destination:u)}
            }
        }
        Text(status).font(.caption).task(id:mode+target+day.monday.key) {
            guard !target.isEmpty else {return}
            week = nil
            let url = Network.base+mode+"?"+mode+"="+target+"&date="+day.monday.key
            status = "Загрузка…"
            do {
                let doc = try await Network.html(url)
                try Task.checkCancellation()
                let id = try doc.select("div[name="+mode+"]").first()?.attr(":value") ?? doc.select("select[name="+mode+"] option[selected]").first()?.attr("value")
                guard id == target else {throw Problem("Сайт вернул другое расписание")}
                week = try Network.table(doc,day.monday,url)
                status = ""
            } catch { if !Task.isCancelled {status = error.localizedDescription} }
        }
        Link("Открыть на сайте РГРТУ",destination:URL(string:Network.base+mode)!)
    }
    func findFree(_ list:[(String,String)]) async {
        let start = roomDate, end = start.addingTimeInterval(5400)
        free = [];checked = 0;failed = 0
        guard start.day == end.day else {checking = false;status = "Выберите время в пределах одного дня";return}
        for item in list {
            if Task.isCancelled || !checking {return}
            do {
                let url = Network.base+"classroom?classroom="+item.0+"&date="+start.monday.key
                let doc = try await Network.html(url)
                let id = try doc.select("div[name=classroom]").first()?.attr(":value") ?? doc.select("select[name=classroom] option[selected]").first()?.attr("value")
                guard id == item.0 else {throw Problem("Другая аудитория")}
                let week = try Network.table(doc,start.monday,url)
                if !week.on(start).contains(where:{$0.start < end && $0.end > start}) {free.append(item.1)}
            } catch { if Task.isCancelled {return};failed += 1 }
            checked += 1
            try? await Task.sleep(nanoseconds:350_000_000)
        }
        checking = false
    }
    func catalog() async {
        target = ""; query = "";options = [];week = nil;status = "Загрузка…"
        do {
            let doc = try await Network.html(Network.base+mode)
            try Task.checkCancellation()
            var list = [(String,String)]()
            if let raw = try doc.select("div[name="+mode+"]").first()?.attr(":options"),
               let array = try JSONSerialization.jsonObject(with:Data(raw.utf8)) as? [[String:Any]] {
                for o in array {
                    if let id = o["value"], let name = o["label"] as? String {list.append((String(describing:id),name))}
                }
            } else {
                for option in try doc.select("select[name="+mode+"] option").array() {
                    list.append((try option.attr("value"),try option.text()))
                }
            }
            options = list.filter { (Int($0.0) ?? 0) > 0 }
            status = options.isEmpty ? "Выберите фильтры на сайте" : ""
        } catch {if !Task.isCancelled {status = error.localizedDescription}}
    }
}
struct ContactBook:View {
    @EnvironmentObject var store:Store
    @State var search = ""
    @State var name = ""
    @State var phone = ""
    @State var error = ""
    @State var rows = UserDefaults.standard.stringArray(forKey:"directory") ?? ["Деканат ФЭ · 19-71 · 72-03-96 · 226","Деканат ФВТ · 19-38 · 72-03-93 · 135","Деканат ФРТ · 19-95 · 72-03-97 · 232"]
    var body:some View {
        TextField("Имя",text:$name)
        TextField("Телефон",text:$phone).keyboardType(.phonePad)
        Button("[ Добавить контакт ]") {
            store.saved.contacts[name] = phone
            name = "";phone = ""
        }.disabled(name.isEmpty || phone.isEmpty)
        ForEach(store.saved.contacts.keys.sorted(),id:\.self) { key in
            HStack {
                Text(key+" · "+(store.saved.contacts[key] ?? ""))
                Spacer()
                Button("×"){store.saved.contacts.removeValue(forKey:key)}
            }
        }
        Divider()
        TextField("Поиск по справочнику",text:$search).padding(10).border(.secondary)
        Button("[ Обновить справочник ]") {Task {await update()}}
        Text(error).font(.caption)
        LazyVStack(alignment:.leading,spacing:12) {
            ForEach(rows.filter{search.isEmpty || $0.localizedCaseInsensitiveContains(search)},id:\.self) {Text($0).textSelection(.enabled)}
        }
        Link("Справочник РГРТУ",destination:URL(string:"https://rsreu.ru/tel")!)
    }
    func update() async {
        do {
            let doc = try await Network.html("https://rsreu.ru/tel")
            var result = [String]()
            for table in try doc.select("table").array() where try table.text().lowercased().contains("внутренний телефон") {
                var section = ""
                for row in try table.select("tr").array() {
                    let cells = try row.children().array().map {try $0.text()}
                    let fields = cells.filter{!$0.isEmpty}
                    if fields.count == 1 {section = fields[0]}
                    if cells.count >= 4 && (cells[1]+cells[2]).contains(where:{$0.isNumber}) {
                        let value = ([section]+fields).filter{!$0.isEmpty}.joined(separator:" · ")
                        if !result.contains(value) {result.append(value)}
                    }
                }
            }
            guard !result.isEmpty else {throw Problem("Пустой справочник")}
            rows = result
            UserDefaults.standard.set(rows,forKey:"directory")
            error = ""
        } catch {self.error = error.localizedDescription}
    }
}
struct Portal: UIViewRepresentable {
    let path:String
    func makeCoordinator() -> Guard {Guard()}
    func makeUIView(context:Context) -> WKWebView {
        let v = WKWebView()
        v.navigationDelegate = context.coordinator
        v.allowsBackForwardNavigationGestures = true
        v.load(URLRequest(url:URL(string:"https://edu.rsreu.ru/"+path)!))
        return v
    }
    func updateUIView(_ uiView:WKWebView,context:Context) {}
    class Guard:NSObject,WKNavigationDelegate {
        func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void) {
            guard let url = action.request.url, url.scheme == "https", url.host == "edu.rsreu.ru", (url.port ?? 443) == 443 else {decisionHandler(.cancel);return}
            decisionHandler(.allow)
        }
    }
}
struct Campus:View {
    @State var tab = ""
    @State var path = "marks"
    @State var query = ""
    var body:some View {
        if tab.isEmpty {
            ForEach(["Расписание и аудитории","Журнал","Контакты","Библиотека"],id:\.self) { title in
                Button("[ "+title+" ]"){tab = title}.padding(.vertical,8)
            }
        } else {
            Button("[ ‹ Университет ]"){tab = ""}
            switch tab {
            case "Журнал":
                Text("Вход на edu.rsreu.ru").font(.caption)
                Picker("Раздел",selection:$path) {
                    Text("Вход").tag("")
                    Text("Оценки").tag("marks")
                    Text("Аттестация").tag("attestation")
                }.pickerStyle(.segmented)
                Portal(path:path).id(path).frame(height:520)
                Link("Открыть в браузере",destination:URL(string:"https://edu.rsreu.ru/"+path)!)
            case "Контакты":ContactBook()
            case "Библиотека":
                TextField("Кафедра",text:$query)
                ForEach(library.indices,id:\.self) {i in
                    if query.isEmpty || library[i].0.localizedCaseInsensitiveContains(query) {
                        Link(library[i].0,destination:URL(string:library[i].1)!)
                    }
                }
            default: Catalog()
            }
        }
    }
}
