import SwiftUI

struct Runner:View {
    @EnvironmentObject var store:Store
    @Environment(\.scenePhase) var phase
    @AppStorage("runnerBest") var best = 0
    @State var playing = false
    @State var lost = false
    @State var y = 0.0
    @State var velocity = 0.0
    @State var x = 340.0
    @State var last = Date()
    @State var score = 0
    let ticker = Timer.publish(every:1.0/50,on:.main,in:.common).autoconnect()
    var body:some View {
        VStack(spacing:18) {
            HStack {Text("Счёт \(score)");Spacer();Text("Рекорд \(best)")}
            GeometryReader { g in
                let scale = g.size.width/360
                ZStack(alignment:.topLeading) {
                    Rectangle().fill(store.skin.panel.opacity(0.65))
                    ForEach(0..<4,id:\.self) { i in
                        Text("···").foregroundStyle(store.skin.fg.opacity(0.4)).offset(x:CGFloat(i*85+12)*scale,y:CGFloat(20+(i%2)*18))
                    }
                    Rectangle().frame(height:2).offset(y:150)
                    Image("pet_dino").interpolation(.none).resizable().scaledToFit().frame(width:38*scale,height:38,alignment:.bottom)
                        .offset(x:36*scale,y:112-y)
                    Rectangle().fill(store.skin.accent).frame(width:17*scale,height:31).offset(x:x*scale,y:119)
                    Rectangle().fill(store.skin.accent).frame(width:29*scale,height:5).offset(x:(x-6)*scale,y:130)
                }.clipped().contentShape(Rectangle()).onTapGesture(perform:tap)
            }.frame(height:170)
            Button(lost ? "[ Ещё раз ]" : playing ? "[ Прыжок ]" : "[ Старт ]",action:tap)
            Text("Коснитесь поля, чтобы перепрыгнуть препятствие.").font(.caption)
        }.onReceive(ticker) { now in
            guard playing && phase == .active else {return}
            let dt = min(0.045,max(0,now.timeIntervalSince(last)))
            last = now
            velocity -= 1050*dt
            y = max(0,y+velocity*dt)
            if y == 0 {velocity = 0}
            x -= (175+min(160,Double(score)*7))*dt
            if x < 67 && x+17 > 42 && y < 28 {
                lost = true;playing = false;best = max(score,best)
            }
            if x < -30 {x = Double.random(in:360...465);score += 1}
        }
    }
    func tap() {
        if !playing {playing = true;lost = false;score = 0;last = Date();x = 340;y = 0;velocity = 0}
        else if y == 0 {velocity = 395}
    }
}
