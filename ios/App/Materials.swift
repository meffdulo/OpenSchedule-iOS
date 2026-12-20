import SwiftUI
import UniformTypeIdentifiers
import CryptoKit

struct Materials:View {
    let lesson:Lesson
    @State var picking = false
    @State var files:[URL] = []
    @State var error = ""
    var folder:URL {
        let key = SHA256.hash(data:Data(lesson.id.utf8)).map { String(format:"%02x",$0) }.joined()
        return FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent(key)
    }
    func reload() {
        files = ((try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []).sorted{$0.lastPathComponent < $1.lastPathComponent}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Button("[ Прикрепить файл ]") {picking = true}
            ForEach(files,id:\.self) { url in
                HStack {
                    ShareLink(item:url) {Text("↗ "+url.lastPathComponent).lineLimit(2)}
                    Spacer()
                    Button("×") {
                        do { try FileManager.default.removeItem(at:url);reload() }
                        catch {self.error = error.localizedDescription}
                    }
                }
            }
            if !error.isEmpty {Text(error).font(.caption)}
        }.onAppear(perform:reload)
        .fileImporter(isPresented:$picking,allowedContentTypes:[.data],allowsMultipleSelection:true) {result in
            defer {reload()}
            do {
                error = ""
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                for url in try result.get() {
                    let access = url.startAccessingSecurityScopedResource()
                    defer {if access {url.stopAccessingSecurityScopedResource()}}
                    try FileManager.default.copyItem(at:url,to:folder.appendingPathComponent(url.lastPathComponent))
                }
            } catch {self.error = error.localizedDescription}
        }
    }
}
