import SwiftUI
import AVFoundation

struct AppleCompanion: View {
    let key: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("sounds") private var sounds = false
    @State private var jump = false
    @State private var audio: AVAudioPlayer?

    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:reduceMotion)) { tick in
            let phase = reduceMotion ? 0 : tick.date.timeIntervalSinceReferenceDate
            Group {
                if key == "macintosh" {
                    MacintoshPet(blink:!reduceMotion && phase.truncatingRemainder(dividingBy:5.2) < 0.18)
                        .offset(y:jump ? -7 : 0)
                } else {
                    Image(systemName:"apple.logo")
                        .font(.system(size:44,weight:.medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors:[Color(rgb:0xFFF9FF),Color(rgb:0xE2B9FF),Color(rgb:0x8952CE),Color(rgb:0xECE2FF)],
                                startPoint:.topLeading,endPoint:.bottomTrailing
                            )
                        )
                        .shadow(color:Color(rgb:0xAD6DFF).opacity(0.8),radius:8)
                        .scaleEffect(jump ? 1.15 : 1 + sin(phase*1.35)*0.035)
                        .rotationEffect(.degrees(reduceMotion ? 0 : sin(phase*1.1)*5))
                        .offset(y:jump ? -8 : reduceMotion ? 0 : sin(phase*1.65)*2.8)
                }
            }
            .frame(width:64,height:54)
        }
        .frame(maxWidth:.infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if sounds { audio = playAppleChime(key) }
            withAnimation(.easeOut(duration:0.16)) { jump = true }
            DispatchQueue.main.asyncAfter(deadline:.now()+0.20) {
                withAnimation(.easeInOut(duration:0.24)) { jump = false }
            }
        }
        .accessibilityLabel(key == "macintosh" ? "Питомец Macintosh" : "Питомец Apple")
        .accessibilityAddTraits(.isButton)
    }
}

private struct MacintoshPet: View {
    let blink: Bool

    var body: some View {
        Canvas { context,size in
            let unit = min(size.width,size.height)/24
            let origin = CGPoint(x:(size.width-24*unit)/2,y:(size.height-24*unit)/2)
            func pixel(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:UInt32) {
                let rect = CGRect(x:origin.x+CGFloat(x)*unit,y:origin.y+CGFloat(y)*unit,
                                  width:CGFloat(w)*unit,height:CGFloat(h)*unit)
                context.fill(Path(rect),with:.color(Color(rgb:Int(color))))
            }
            // Case, inset CRT, lower drive and foot of the original compact computer.
            pixel(4,1,16,20,0x4A4942)
            pixel(3,2,18,18,0x4A4942)
            pixel(4,2,15,18,0xD4C8AB)
            pixel(5,2,14,2,0xF5EDD8)
            pixel(4,4,2,15,0xEAE0C7)
            pixel(19,3,1,17,0xA69B85)
            pixel(6,5,12,10,0x705D50)
            pixel(7,6,10,8,0x213B35)
            pixel(7,6,10,1,0x426154)
            pixel(8,7,8,6,0x2F5143)
            let eye = blink ? 1 : 2
            pixel(10,8,1,eye,0xCEE6C0)
            pixel(14,8,1,eye,0xCEE6C0)
            pixel(10,11,1,1,0xC5E7BA)
            pixel(14,11,1,1,0xC5E7BA)
            pixel(11,12,3,1,0xC5E7BA)
            pixel(12,17,6,1,0x685E50)
            pixel(7,17,2,1,0xA59A80)
            let rainbow: [UInt32] = [0x61B658,0xF3BA32,0xE67B33,0xD9483B,0x965494,0x289BCD]
            for (index,color) in rainbow.enumerated() {
                pixel(6+index,19,1,1,color)
            }
            pixel(5,21,14,1,0x8B816D)
            pixel(3,22,18,1,0x4A4942)
            pixel(4,22,16,1,0xBAAE95)
        }
        .frame(width:54,height:54)
        .accessibilityHidden(true)
    }
}

func playAppleChime(_ key: String) -> AVAudioPlayer? {
    let name = key == "macintosh" ? "macintosh-chime" : "glass-chime"
    guard let url = Bundle.main.url(forResource:name,withExtension:"wav") else { return nil }
    do {
        try AVAudioSession.sharedInstance().setCategory(.ambient,mode:.default)
        let player = try AVAudioPlayer(contentsOf:url)
        player.play()
        return player
    } catch { return nil }
}
