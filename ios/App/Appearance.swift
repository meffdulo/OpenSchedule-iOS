import SwiftUI
import AVFoundation

struct AppearanceScreen: View {
    @EnvironmentObject private var store: Store
    let close: () -> Void

    var body: some View {
        let skin = store.skin
        VStack(spacing:0) {
            if skin == .mac { Stripe() }
            HStack {
                Text("Оформление").font(skin.font(17)).bold()
                Spacer()
                Button(action:close) {
                    Text("[ Закрыть ]").padding(.vertical,12)
                        .contentShape(Rectangle())
                }
            }
            Rectangle().fill(skin.border).frame(height:1)
            ScrollView(showsIndicators:false) {
                AppearanceControls().padding(.vertical,16)
            }
        }
        .padding(.horizontal,16)
        .font(skin.font(14))
        .foregroundStyle(skin.fg)
        .tint(skin.accent)
        .buttonStyle(.plain)
        .background(Paper(skin:skin,art:store.config.art).ignoresSafeArea())
        .preferredColorScheme(skin.pale ? .light : .dark)
    }
}

struct AppearanceControls: View {
    @EnvironmentObject private var store: Store
    @AppStorage("typeface") private var typeface = "Тема"
    @AppStorage("myPet") private var customPet = false
    @AppStorage("sounds") private var sounds = false
    @State private var choosingPet = false
    @State private var choosingFont = false
    @State private var section = "Темы"
    @State private var player: AVAudioPlayer?
    private var skin: Skin { store.skin }

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:6) {
                ForEach(["Темы","Интерфейс","Питомцы"],id:\.self) { title in
                    Button { section = title } label: {
                        Text(title).font(skin.font(12)).frame(maxWidth:.infinity,minHeight:44)
                            .background(AppearanceSurface(skin:skin,selected:section == title))
                            .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(section == title ? .isSelected : [])
                }
            }
            if section == "Темы" {
                themes
            } else if section == "Интерфейс" {
                interface
            } else {
                companions
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth:.infinity,alignment:.leading)
    }

    private var themes: some View {
        VStack(alignment:.leading,spacing:8) {
            LazyVGrid(columns:[GridItem(.flexible(),spacing:8),GridItem(.flexible(),spacing:8)],spacing:8) {
                ForEach(Skin.allCases,id:\.self) { theme in
                    Button { store.chooseTheme(theme) } label: {
                        ThemePreview(theme:theme, selected:skin == theme)
                    }
                    .accessibilityAddTraits(skin == theme ? .isSelected : [])
                }
            }
            if skin == .custom { CustomColors() }
        }
    }

    private var interface: some View {
        VStack(alignment:.leading,spacing:12) {
            check("Фон",isOn:$store.saved.config.art)
            check("Центрировать пары",isOn:$store.saved.config.center)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                ForEach(["Линии","Карточки","Рамки","Орнамент"],id:\.self) { frame in
                    Button { store.saved.config.frame = frame } label: {
                        Text(frame).frame(maxWidth:.infinity,minHeight:44)
                            .background(AppearanceSurface(skin:skin,selected:store.config.frame == frame))
                            .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(store.config.frame == frame ? .isSelected : [])
                }
            }
            Text("Заливка карточек · \(Int(store.config.opacity*100))%")
            Slider(value:$store.saved.config.opacity,in:0...1).tint(skin.accent)
            Button { choosingFont.toggle() } label: {
                choiceLabel("Шрифт",value:typeface,expanded:choosingFont)
            }
            if choosingFont {
                ForEach(["Тема","Системный","JetBrains Mono","GNU Unifont","Fira Code"],id:\.self) { font in
                    Button {
                        typeface = font
                        choosingFont = false
                        store.objectWillChange.send()
                    } label: { choiceLabel(font,value:typeface == font ? "✓" : "",expanded:false,arrow:false) }
                }
            }
        }
    }

    private var companions: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Питомец").font(skin.font(15)).bold()
            Button { choosingPet.toggle() } label: {
                choiceLabel("Питомец",value:petName,expanded:choosingPet)
            }
            if choosingPet {
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                    ForEach(pets.indices,id:\.self) { index in
                        Button {
                            customPet = false
                            store.saved.config.cat = index
                            choosingPet = false
                        } label: {
                            HStack {
                                Text(pets[index].0).lineLimit(2)
                                Spacer(minLength:2)
                                if !customPet && store.config.cat == index { Text("✓") }
                            }
                            .padding(8).frame(maxWidth:.infinity,minHeight:44)
                            .background(AppearanceSurface(skin:skin,selected:!customPet && store.config.cat == index))
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
            if store.config.cat > 0 { Pet(number:store.config.cat).frame(height:60) }
            Button {
                sounds.toggle()
                if sounds { playSound() }
            } label: {
                settingRow("Звук питомца",enabled:sounds)
            }
            .accessibilityValue(sounds ? "Включено" : "Выключено")
            Personalize()
        }
    }

    private var petName: String {
        if customPet { return "Свой питомец" }
        return pets.indices.contains(store.config.cat) ? pets[store.config.cat].0 : "Нет"
    }
    private func settingRow(_ title: String, enabled: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(enabled ? "[ ✓ ]" : "[   ]").foregroundStyle(skin.accent)
        }
        .padding(.horizontal,skin == .glass ? 10 : 0)
        .frame(minHeight:44)
        .background {
            if skin == .glass { AppearanceSurface(skin:skin,selected:enabled) }
        }
        .contentShape(Rectangle())
    }
    private func check(_ title: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            settingRow(title,enabled:isOn.wrappedValue)
        }.accessibilityValue(isOn.wrappedValue ? "Включено" : "Выключено")
    }
    private func choiceLabel(_ title: String, value: String, expanded: Bool, arrow: Bool = true) -> some View {
        HStack {
            Text(title)
            Spacer(minLength:8)
            Text(value).foregroundStyle(skin.accent).multilineTextAlignment(.trailing)
            if arrow { Text(expanded ? "⌃" : "⌄") }
        }
        .padding(10).frame(minHeight:44)
        .background(AppearanceSurface(skin:skin,selected:expanded))
        .contentShape(Rectangle())
    }
    private func playSound() {
        let key = pets.indices.contains(store.config.cat) ? pets[store.config.cat].1 : ""
        if ["macintosh","glass_apple"].contains(key) {
            player = playAppleChime(key)
            return
        }
        let name = key == "ash" ? "cat_softpaw_meow" : key == "demon_1" ? "lilith_reaction" : "cat_meow"
        guard let url = Bundle.main.url(forResource:name,withExtension:"mp3") else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient,mode:.default)
            player = try AVAudioPlayer(contentsOf:url)
            player?.play()
        } catch { player = nil }
    }
}

private struct ThemePreview: View {
    let theme: Skin
    let selected: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            if theme == .mac { Stripe() }
            HStack(spacing:4) {
                Text(theme.rawValue).font(theme.font(12)).lineLimit(2)
                Spacer(minLength:0)
                Text(selected ? "✓" : "").foregroundStyle(theme.accent)
            }
            Spacer(minLength:0)
            Text("08:10–09:45").font(theme.font(10)).foregroundStyle(theme.fg.opacity(0.8))
            Text("Расписание").font(theme.font(12)).bold()
                .padding(5).frame(maxWidth:.infinity,alignment:.leading)
                .background {
                    if theme == .glass { GlassSurface(opacity:0.6) }
                    else { theme.panel.opacity(0.8) }
                }
                .overlay { if theme.ornate { Ornament(skin:theme) } }
        }
        .padding(9).frame(height:96)
        .foregroundStyle(theme.fg)
        .background(Paper(skin:theme))
        .overlay {
            RoundedRectangle(cornerRadius:theme == .glass ? 13 : 0)
                .strokeBorder(selected ? skinSelection : theme.border,lineWidth:selected ? 2 : 1)
                .allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius:theme == .glass ? 13 : 0))
        .contentShape(Rectangle())
    }
    private var skinSelection: Color { theme.accent }
}

struct AppearanceSurface: View {
    let skin: Skin
    var selected = false
    var body: some View {
        Group {
            if skin == .glass {
                GlassSurface(opacity:0.25,highlighted:selected)
            } else {
                Rectangle().fill(selected ? skin.panel : skin.bg.opacity(0.65))
                    .overlay { Rectangle().stroke(selected ? skin.accent : skin.border) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
