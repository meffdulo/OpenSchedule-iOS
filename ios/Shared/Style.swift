import SwiftUI
import AppIntents

extension Color {
    init(rgb:Int) { self.init(red:Double(rgb>>16 & 255)/255, green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255) }
}
enum Skin:String, AppEnum, Codable, CaseIterable {
    case shh = "Shhware", soft = "Softpaw", uni = "RSREU", jungle = "Jungle", aqua = "Aquatic", winter = "Winter", space = "Space", desert = "Desert", lain = "Lain", eye = "Atheism", night = "Noctiflora", light = "Noctiflora Light", kyo = "Kyouran", custom = "Custom", mac = "Macintosh ‘84"
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Тема"
    static var caseDisplayRepresentations: [Skin:DisplayRepresentation] = [
        .shh: "Shhware",
        .soft: "Softpaw",
        .uni: "RSREU",
        .jungle: "Jungle",
        .aqua: "Aquatic",
        .winter: "Winter",
        .space: "Space",
        .desert: "Desert",
        .lain: "Lain",
        .eye: "Atheism",
        .night: "Noctiflora",
        .light: "Noctiflora Light",
        .kyo: "Kyouran",
        .custom: "Custom",
        .mac: "Macintosh ‘84"
    ]
    var palette:(Int,Int,Int,Int,String) {
        switch self {
        case .shh: return (0,0xFFFFFF,0xFFFFFF,0x252525,"shhware_eye_background")
        case .soft: return (0xFFFAFD,0x51345D,0xAD5297,0xEEDAF8,"softpaw_pattern")
        case .uni: return (0xFFFFFF,0x142F44,0x005A91,0xE5EDF3,"")
        case .jungle: return (0x10251B,0xE2F4CF,0xA8D982,0x294B32,"scene_jungle")
        case .aqua: return (0x102C3B,0xE1F7FF,0x76DCD5,0x20475C,"scene_aquatic")
        case .winter: return (0x172C42,0xF1F9FF,0xFFCE86,0x32495C,"scene_winter")
        case .space: return (0x151328,0xF0E5FF,0xBC9BFF,0x302849,"scene_space")
        case .desert: return (0x302219,0xFFEACB,0xF6BD79,0x59402B,"scene_desert")
        case .lain: return (0x08090B,0xF6F6F4,0xFFBEC2,0x282A2D,"backdrop_lain")
        case .eye: return (0x130F13,0xFFF3DC,0xFFD37F,0x532B24,"backdrop_atheism")
        case .night: return (0x10070F,0xFFEFF2,0xEFC1D4,0x63213B,"lily_dark")
        case .light: return (0xFFF7F0,0x391327,0x871844,0xF7CCDA,"lily_light")
        case .kyo: return (0x090909,0xFFFFFF,0xEEEEEE,0x383838,"higan_bloom")
        case .custom: return (UserDefaults.standard.integer(forKey:"paper"),0xFFFFFF,UserDefaults.standard.object(forKey:"ink") as? Int ?? 0x9DEACA,0x333333,"")
        case .mac: return (0xF1EEDD,0x22221F,0x225C96,0xDAD7C8,"")
        }
    }
    var bg:Color { Color(rgb:palette.0) }
    var fg:Color { Color(rgb:palette.1) }
    var accent:Color { Color(rgb:palette.2) }
    var panel:Color { Color(rgb:palette.3) }
    var pale:Bool { [.mac,.light,.uni,.soft].contains(self) }
    func font(_ n:CGFloat) -> Font {
        switch UserDefaults.standard.string(forKey:"typeface") {
        case "Системный": return .system(size:n)
        case "JetBrains Mono": return .custom("JetBrainsMono-Regular",size:n)
        case "Fira Code": return .custom("FiraCode-Regular",size:n)
        default:return self == .uni ? .system(size:n) : .custom(self == .mac ? "FiraCode-Regular" : "JetBrainsMono-Regular",size:n)
        }
    }
    func tint(_ lesson:Lesson) -> Color {
        switch lesson.type {
        case "Лекция": return Color(rgb:pale ? 0x216853 : 0xBDE6D7)
        case "Практика": return Color(rgb:pale ? 0x264F89 : 0xBDDEFF)
        case "Лабораторная": return Color(rgb:pale ? 0x9A2846 : 0xFFC1CB)
        default:return accent
        }
    }
}
func personalURL(_ isPet:Bool) -> URL {
    FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent(isPet ? "companion.png" : "wall.png")
}
struct Paper:View {
    let skin:Skin
    var art = true
    var artwork:UIImage? {
        if skin == .custom {return UIImage(contentsOfFile:personalURL(false).path)}
        return skin.palette.4.isEmpty ? nil : UIImage(named:skin.palette.4)
    }
    var body:some View {
        skin.bg.overlay {
            if art, let img = artwork {
                GeometryReader { g in
                    Image(uiImage:img).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped().opacity(0.35)
                }
            }
        }
    }
}
struct Stripe: View {
    var body:some View {
        HStack(spacing:0) {
            ForEach([0x61B658,0xF3BA32,0xE67B33,0xD9483B,0x965494,0x289BCD],id:\.self) { Color(rgb:$0) }
        }.frame(height:5).accessibilityHidden(true)
    }
}

struct Ornament:View {
    let skin:Skin
    var body:some View {
        let names:[Skin:String] = [.lain:"widget_wired",.eye:"widget_eye",.kyo:"ky_fine_filament",.night:"widget_lilies",.light:"widget_lilies_light"]
        if let name = names[skin], let original = UIImage(named:name)?.cgImage,
           let image = original.cropping(to:CGRect(x:1,y:1,width:original.width-2,height:original.height-2)) {
            let x = min(22,CGFloat(image.width)/6-1)
            let y = min(22,CGFloat(image.height)/6-1)
            Image(decorative:image,scale:3).resizable(capInsets:EdgeInsets(top:y,leading:x,bottom:y,trailing:x))
                .allowsHitTesting(false)
        }
    }
}
