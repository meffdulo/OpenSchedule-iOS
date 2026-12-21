import SwiftUI
import PhotosUI

struct Personalize:View {
    @EnvironmentObject var store:Store
    @State private var selection:PhotosPickerItem?
    @State private var choosingPhoto = false
    @State private var importingPet = false
    @State var status = ""
    @AppStorage("myPet") var custom = false
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Button { openPicker(pet:false) } label: { actionRow("Свой фон") }
            Button { openPicker(pet:true) } label: { actionRow("Свой питомец") }
            if FileManager.default.fileExists(atPath:personalURL(true).path) {
                Button {
                    custom.toggle()
                    if custom { store.saved.config.cat = max(1,store.config.cat) }
                } label: { actionRow(custom ? "Используется свой питомец ✓" : "Использовать свой питомец") }
            }
            if FileManager.default.fileExists(atPath:personalURL(false).path) {
                Button {
                    do {
                        try FileManager.default.removeItem(at:personalURL(false))
                        status = "Фон удалён"
                        store.objectWillChange.send()
                    } catch { status = error.localizedDescription }
                } label: { actionRow("Сбросить свой фон") }
            }
            if !status.isEmpty { Text(status).font(.caption) }
        }
        .photosPicker(isPresented:$choosingPhoto,selection:$selection,matching:.images)
        .onChange(of:selection) { _,item in
            guard let item else { return }
            let pet = importingPet
            Task { await importPhoto(item,pet); selection = nil }
        }
    }
    private func openPicker(pet:Bool) {
        importingPet = pet
        selection = nil
        choosingPhoto = true
    }
    private func actionRow(_ title:String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("›").foregroundStyle(store.skin.accent)
        }
        .padding(10).frame(minHeight:44)
        .background(AppearanceSurface(skin:store.skin))
        .contentShape(Rectangle())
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
            else {
                store.chooseTheme(.custom)
                store.saved.config.art = true
            }
            status = "Сохранено на iPhone"
        } catch { status = error.localizedDescription }
    }
}
