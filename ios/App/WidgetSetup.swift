import SwiftUI
import WidgetKit

struct WidgetSetup: View {
    @EnvironmentObject private var store:Store
    @State private var count:Int?
    @State private var message = ""

    private var extensionInstalled:Bool {
        guard let directory = Bundle.main.builtInPlugInsURL,
              let urls = try? FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil)
        else { return false }
        return urls.contains { url in
            guard url.pathExtension == "appex", let bundle = Bundle(url:url),
                  let spec = bundle.infoDictionary?["NSExtension"] as? [String:Any]
            else { return false }
            return spec["NSExtensionPointIdentifier"] as? String == "com.apple.widgetkit-extension"
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            Text(extensionInstalled ? "Расширение виджетов найдено ✓" : "Расширение виджетов отсутствует")
                .bold().foregroundStyle(extensionInstalled ? store.skin.accent : .red)
            if !extensionInstalled {
                Text("При установке IPA через AltStore выберите Keep App Extensions, чтобы сохранить Timetable. Обновляйте приложение поверх установленной версии.")
            } else {
                Text("Удерживайте пустое место на экране «Домой» → Изменить → Добавить виджет. Найдите OpenSchedule или Расписание.")
                Text("«РГРТУ · 620» — готовый виджет с расписанием группы 620 и темой Liquid Glass. «OpenSchedule» позволяет выбрать любую группу и тему.")
                Text("Удерживайте добавленный OpenSchedule → Изменить виджет → задайте группу 620 и факультет 2 (ФЭ).")
                if let count { Text("Установлено виджетов: \(count)") }
                Button {
                    WidgetCenter.shared.reloadAllTimelines()
                    check()
                } label: {
                    Text("[ Обновить данные виджетов ]")
                        .padding(12).frame(maxWidth:.infinity)
                        .background(AppearanceSurface(skin:store.skin))
                        .contentShape(Rectangle())
                }
                if !message.isEmpty { Text(message).font(store.skin.font(12)) }
            }
        }.task {check()}
    }
    private func check() {
        WidgetCenter.shared.getCurrentConfigurations { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let widgets):
                    count = widgets.count
                    message = ""
                case .failure:
                    count = nil
                    message = "iOS пока не вернула список установленных виджетов. Проверьте меню виджетов на экране «Домой»."
                }
            }
        }
    }
}
