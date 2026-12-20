import SwiftUI
import PhotosUI

struct Personalize:View {
    @EnvironmentObject var store:Store
    @State var image:PhotosPickerItem?
    @State var pet:PhotosPickerItem?
    @State var status = ""
    @AppStorage("typeface") var typeface = "Тема"
    @AppStorage("myPet") var custom = false
    var body:some View {
        Picker("Шрифт",selection:$typeface) {
            ForEach(["Тема","Системный","JetBrains Mono","Fira Code"],id:\.self){ Text($0) }
        }.onChange(of:typeface) {_,_ in store.objectWillChange.send()}
        PhotosPicker("[ Свой фон для Custom ]",selection:$image,matching:.images)
            .onChange(of:image){_,item in Task {await importPhoto(item,false)}}
        PhotosPicker("[ Свой питомец ]",selection:$pet,matching:.images)
            .onChange(of:pet){_,item in Task {await importPhoto(item,true)}}
        if FileManager.default.fileExists(atPath:personalURL(true).path) {
            Toggle("Свой питомец",isOn:$custom)
        }
        if FileManager.default.fileExists(atPath:personalURL(false).path) {
            Button("[ Сбросить свой фон ]") {
                try? FileManager.default.removeItem(at:personalURL(false))
                store.objectWillChange.send()
            }
        }
        if !status.isEmpty {Text(status).font(.caption)}
    }
    @MainActor func importPhoto(_ item:PhotosPickerItem?,_ isPet:Bool) async {
        guard let item else {return}
        do {
            guard let data = try await item.loadTransferable(type:Data.self),let source = UIImage(data:data) else {throw Problem("Не удалось прочитать изображение")}
            let side:CGFloat = isPet ? 240 : 1440
            let factor = min(1,side/max(source.size.width,source.size.height))
            let size = CGSize(width:source.size.width*factor,height:source.size.height*factor)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let png = UIGraphicsImageRenderer(size:size,format:format).pngData { _ in source.draw(in:CGRect(origin:.zero,size:size)) }
            try png.write(to:personalURL(isPet),options:.atomic)
            if isPet { custom = true; store.saved.config.cat = max(1,store.config.cat) }
            else {store.saved.config.art = true;store.saved.config.skin = .custom}
            status = "Сохранено на iPhone"
        } catch { status = error.localizedDescription }
    }
}
