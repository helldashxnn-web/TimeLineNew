import SwiftUI
import PhotosUI
import UIKit

let ice = Color(red: 0.63, green: 0.83, blue: 1)
struct MetalBackdrop: View {
    var body: some View { GeometryReader { g in Image("MetalBackground").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }.ignoresSafeArea().accessibilityHidden(true) }
}
struct GlassPanel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }.padding(.horizontal, 14)
            .background { RoundedRectangle(cornerRadius: 23).fill(LinearGradient(colors: [.white.opacity(0.10), Color(red: 0.11,green: 0.18,blue: 0.27).opacity(0.28), .white.opacity(0.045)], startPoint: .topLeading, endPoint: .bottomTrailing)) }
            .glassEffect(.regular, in: .rect(cornerRadius: 23))
            .overlay { RoundedRectangle(cornerRadius: 23).strokeBorder(LinearGradient(colors: [ice.opacity(0.43), .white.opacity(0.07), ice.opacity(0.20)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8).allowsHitTesting(false) }
            .shadow(color: .black.opacity(0.25), radius: 12, y: 7)
    }
}
struct Line: View { var body: some View { Rectangle().fill(.white.opacity(0.12)).frame(height: 0.5).padding(.leading, 35) } }
struct Item<Content: View>: View {
    let title: String; let symbol: String; @ViewBuilder var content: Content
    init(_ title: String, _ symbol: String, @ViewBuilder content: () -> Content) { self.title = title; self.symbol = symbol; self.content = content() }
    var body: some View { HStack(spacing: 12) { Image(systemName: symbol).font(.system(size: 19,weight: .medium)).foregroundStyle(ice).frame(width: 24); Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(.white); Spacer(minLength: 5); content }.padding(.vertical, 12).frame(minHeight: 53) }
}
struct SectionTitle: View { var title: String; init(_ title: String) { self.title = title }; var body: some View { Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ice.opacity(0.8)).frame(maxWidth: .infinity,alignment: .leading).padding(.leading, 5) } }
struct Choice: View {
    let title: String; let symbol: String; let choices: [String]; @Binding var value: String
    var body: some View { Menu { ForEach(choices,id: \.self) { s in Button { value = s } label: { if s == value { Label(s,systemImage: "checkmark") } else { Text(s) } } } } label: { Item(title,symbol) { Text(value).font(.system(size: 13)).foregroundStyle(ice).multilineTextAlignment(.trailing); Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary) } }.buttonStyle(.plain) }
}
struct Page<Content: View>: View {
    let title: String; @ViewBuilder var content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View { ScrollView { VStack(alignment: .leading,spacing: 14) { content }.padding(.horizontal, 19).padding(.vertical, 12).padding(.bottom, 25) }.background { MetalBackdrop() }.navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbarBackgroundVisibility(.hidden, for: .navigationBar).tint(ice) }
}
struct ShineButton: View {
    let title: String; let icon: String; let action: () -> Void
    var body: some View { Button(action: action) { Label(title, systemImage: icon).font(.system(size: 17,weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical,16).background { Capsule().fill(LinearGradient(stops: [.init(color: ice.opacity(0.72),location: 0),.init(color: .blue.opacity(0.13),location: 0.24),.init(color: .black.opacity(0.22),location: 0.52),.init(color: ice.opacity(0.48),location: 1)], startPoint: .topLeading,endPoint: .bottomTrailing)) }.glassEffect(.regular.interactive(),in: .capsule).overlay { Capsule().strokeBorder(LinearGradient(colors:[.white.opacity(0.95),ice.opacity(0.25),.white.opacity(0.8)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1) }.shadow(color: ice.opacity(0.34),radius:12) }.buttonStyle(.plain) }
}
struct Home: View {
    @StateObject private var store = Store(); @State private var run = false; @State private var preview = false
    var body: some View { NavigationStack { ScrollView { VStack(spacing: 19) {
        VStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath").font(.system(size: 83,weight: .light)).foregroundStyle(LinearGradient(colors:[.white,ice,.white,.blue.opacity(0.75)],startPoint:.topLeading,endPoint:.bottomTrailing)).shadow(color:ice.opacity(0.8),radius: 10).shadow(color:.blue.opacity(0.5),radius:22).padding(.top, 21).padding(.bottom, 7)
            HStack(alignment: .firstTextBaseline,spacing: 8) { Text("TimeLine").font(.system(size: 40,weight:.semibold)).tracking(-2); Text("2.4").font(.title2.weight(.light)).foregroundStyle(ice) }
            Text("Управляй временем").font(.subheadline).foregroundStyle(.white.opacity(0.72))
        }.frame(maxWidth:.infinity)
        ShineButton(title:"Начать фокус",icon:"play.fill") { run = true }.padding(.vertical, 7)
        GlassPanel {
            NavigationLink { Performance(store:store) } label: { Item("Настройки фокуса","slider.horizontal.3") { Image(systemName:"chevron.right").font(.caption).foregroundStyle(ice) } }; Line()
            NavigationLink { DisplaySettings(store:store) } label: { Item("Внешний вид","paintpalette") { Image(systemName:"chevron.right").font(.caption).foregroundStyle(ice) } }; Line()
            NavigationLink { Profiles(store:store) } label: { Item("Профили","square.stack.3d.up") { Image(systemName:"chevron.right").font(.caption).foregroundStyle(ice) } }; Line()
            Button { preview = true } label: { Item("Предпросмотр","eye") { Image(systemName:"chevron.right").font(.caption).foregroundStyle(ice) } }
        }.buttonStyle(.plain)
        NavigationLink { Instructions() } label: { Label("Инструкция",systemImage:"questionmark.circle").font(.subheadline).padding(.horizontal,19).padding(.vertical,12).glassEffect(.regular.interactive(),in:.capsule) }.buttonStyle(.plain)
        Text("2.4  /  iOS 26").font(.caption.monospaced()).foregroundStyle(.secondary)
    }.padding(24) }.background { MetalBackdrop() }.toolbar(.hidden,for:.navigationBar) }.fullScreenCover(isPresented:$run) { Show(store:store,preview:false) }.fullScreenCover(isPresented:$preview) { Show(store:store,preview:true) } }
}
struct Performance: View {
    @ObservedObject var store: Store
    var body: some View { Page("Настройки фокуса") {
        SectionTitle("Основные")
        GlassPanel {
            Choice(title:"Цифровая сетка",symbol:"circle.grid.3x3",choices:["Видимая","Полускрытая","Невидимая"],value:$store.config.grid); Line()
            if store.config.gridMode == "Полускрытая" { VStack(alignment:.leading) { Text("Видимость: \(Int((store.config.faint ?? 0.08)*100))% ").font(.caption); Slider(value:Binding(get:{store.config.faint ?? 0.08},set:{store.config.faint=$0}),in:0.02...0.2) }.padding(.vertical,8); Line() }
            Item("Включить цифру 0","0.circle") { Toggle("",isOn:$store.config.zero).labelsHidden() }; Line()
            Choice(title:"Направление времени",symbol:"arrow.left.arrow.right",choices:["Назад","Вперёд"],value:$store.config.direction); Line()
            Item("Доп. минуты: \(store.config.extra)","plus.circle") { Stepper("",value:$store.config.extra,in:0...1440).labelsHidden() }; Line()
            Item("Точное начальное время","clock") { Toggle("",isOn:$store.config.exact).labelsHidden() }
            if store.config.exact { Line(); Item("Часы: \(store.config.targetHour)","clock") { Stepper("",value:$store.config.targetHour,in:0...23).labelsHidden() }; Line(); Item("Минуты: \(store.config.targetMinute)","timer") { Stepper("",value:$store.config.targetMinute,in:0...59).labelsHidden() } }
        }
        SectionTitle("Анимация")
        GlassPanel {
            Item("Плавная перемотка","play.circle") { Toggle("",isOn:$store.config.animate).labelsHidden() }; Line()
            VStack(alignment:.leading,spacing:4) { Item("Скорость","speedometer") { Text("\(Int(store.config.speed)) мин/с").font(.caption).foregroundStyle(ice) }; Slider(value:$store.config.speed,in:1...60,step:1).padding(.bottom,12) }; Line()
            VStack(alignment:.leading,spacing:4) { Item("Задержка запуска","hourglass") { Text("\(store.config.delay,specifier:"%.1f") с").font(.caption).foregroundStyle(ice) }; Slider(value:$store.config.delay,in:0...10,step:0.5).padding(.bottom,12) }; Line()
            Choice(title:"Активация",symbol:"hand.tap",choices:["Касание","Касание с вибрацией","Кнопки громкости"],value:$store.config.trigger)
        }
        if store.config.triggerMode == "Кнопки громкости" { Text("Экспериментально: iOS может показать индикатор или изменить громкость. На максимуме или минимуме одна из кнопок может не сработать.").font(.caption).foregroundStyle(.secondary) }
        SectionTitle("Обратная связь")
        GlassPanel { Item("Умная вибрация","waveform.path") { Toggle("",isOn:$store.config.haptics).labelsHidden() }; Line(); Item("Смена минуты","bell.badge") { Toggle("",isOn:$store.config.alert).labelsHidden() } }
    }.tint(ice) }
}
struct DisplaySettings: View {
    @ObservedObject var store: Store; @State private var reference: PhotosPickerItem?; @State private var wallpaper: PhotosPickerItem?; @State private var message = ""; @State private var notice = false
    var body: some View { Page("Внешний вид") {
        SectionTitle("Изображения")
        HStack(alignment:.top,spacing:14) {
            PhotosPicker(selection:$reference,matching:.images) { photoTile(store.photo,"Образец с часами") }.buttonStyle(.plain)
            PhotosPicker(selection:$wallpaper,matching:.images) { photoTile(store.clean,"Чистые обои") }.buttonStyle(.plain)
        }
        Text("Загрузите чистые обои без часов, даты и системных панелей. Одного образца с часами достаточно: приложение подберёт положение, размер и максимально похожий стиль автоматически.").font(.caption).foregroundStyle(.white.opacity(0.68))
        GlassPanel {
            Button { Task { message = await store.detect() ? store.referenceMessage : "Часы не найдены. Настройте их вручную."; notice = true } } label: { Item("Определить часы автоматически","viewfinder") { Image(systemName:"chevron.right").font(.caption) } }.buttonStyle(.plain); Line()
            NavigationLink { ClockEditor(store:store) } label: { Item("Настройка часов","clock") { Image(systemName:"chevron.right").font(.caption) } }.buttonStyle(.plain); Line()
            NavigationLink { MaskEditor(store:store) } label: { Item("Область распознавания","rectangle.dashed") { Image(systemName:"chevron.right").font(.caption) } }.buttonStyle(.plain)
        }
        GlassPanel {
            Choice(title:"Цвет текста",symbol:"circle.lefthalf.filled",choices:["Авто","Белый","Чёрный","Свой"],value:Binding(get:{store.config.mode},set:{store.config.colorMode=$0})); Line()
            Choice(title:"Формат времени",symbol:"globe",choices:["24 часа","12 часов"],value:$store.config.format); Line()
            Item("Нижние кнопки","flashlight.off.fill") { Toggle("",isOn:$store.config.shortcuts).labelsHidden() }
        }
        SectionTitle("Верхняя панель")
        GlassPanel {
            Item("Оператор","antenna.radiowaves.left.and.right") {
                TextField("Название",text:Binding(get:{store.config.carrier},set:{store.config.carrierText=String($0.prefix(24))}))
                    .multilineTextAlignment(.trailing).textInputAutocapitalization(.never).autocorrectionDisabled().foregroundStyle(ice)
            }; Line()
            Button { message = store.detectCarrier() ? "Название прочитано с образца: \(store.config.carrier)" : "Оператор не распознан. Введите название вручную."; notice = true } label: {
                Item("Считать оператора с образца","viewfinder") { Image(systemName:"chevron.right").font(.caption) }
            }.buttonStyle(.plain); Line()
            Item("Значок беззвучного режима","bell.slash") { Toggle("",isOn:Binding(get:{store.config.showSilent},set:{store.config.silentIcon=$0})).labelsHidden() }; Line()
            Item("Палочки связи: \(store.config.bars)","antenna.radiowaves.left.and.right") { Stepper("",value:Binding(get:{store.config.bars},set:{store.config.signalBars=$0}),in:0...4).labelsHidden() }
        }
        Text("Заряд батареи и подключение Wi-Fi обновляются автоматически. Оператор, значок беззвучного режима и уровень сигнала настраиваются вручную; iOS не предоставляет надёжного публичного доступа к этим данным.").font(.caption).foregroundStyle(.white.opacity(0.68))
        SectionTitle("Предпросмотр")
        GeometryReader { g in LockFace(store:store,date:Date(),canvas:g.size) }.aspectRatio(440.0/956,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:22)).overlay { RoundedRectangle(cornerRadius:22).stroke(ice.opacity(0.4),lineWidth:1) }.frame(maxWidth:240).frame(maxWidth:.infinity)
    }.onChange(of:reference) { _,item in load(item,false) }.onChange(of:wallpaper) { _,item in load(item,true) }.alert("Распознавание",isPresented:$notice) { Button("ОК",role:.cancel) {} } message:{Text(message)} }
    func photoTile(_ image:UIImage?,_ name:String)->some View { VStack(spacing:8) { GeometryReader { g in ZStack { Color.black.opacity(0.5); if let image { Image(uiImage:image).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped() } else { Image(systemName:"photo.badge.plus").font(.title).foregroundStyle(ice) } } }.aspectRatio(440.0/956,contentMode:.fit).frame(maxWidth:110).clipShape(RoundedRectangle(cornerRadius:14)).overlay { RoundedRectangle(cornerRadius:14).stroke(ice.opacity(0.7),lineWidth:1) }; Text(name).font(.caption.weight(.medium)).multilineTextAlignment(.center) }.frame(maxWidth:.infinity) }
    func load(_ item:PhotosPickerItem?,_ clean:Bool) { Task { if let data = try? await item?.loadTransferable(type:Data.self),let image=UIImage(data:data) { store.setPhoto(image,clean:clean); if store.photo != nil { _ = await store.detect() } } } }
}
struct Profiles: View {
    @ObservedObject var store:Store; @State private var name=""
    var body:some View { Page("Профили") { SectionTitle("Новый профиль"); GlassPanel { TextField("Название профиля",text:$name).padding(.vertical,15); Line(); Button { store.profiles.append(Profile(name:name,config:store.config)); name="" } label:{Item("Сохранить настройки","plus.circle") { Image(systemName:"checkmark") }}.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }; SectionTitle("Сохранённые"); ForEach(store.profiles) { p in GlassPanel { HStack { Button { var c=p.config; c.grid=c.gridMode; c.trigger=c.triggerMode; store.config=c; store.refreshColors() } label:{Item(p.name,"square.stack.3d.up") { if p.config == store.config { Image(systemName:"checkmark.circle.fill").foregroundStyle(ice) } }}.buttonStyle(.plain); Menu { Button("Удалить",role:.destructive) { store.profiles.removeAll{$0.id==p.id} } } label:{Image(systemName:"ellipsis").padding(8)} } } }; if store.profiles.isEmpty { Text("Пока нет сохранённых профилей").font(.subheadline).foregroundStyle(.secondary) } } }
}
struct Instructions: View { var body:some View { Page("Инструкция") { SectionTitle("01 / Подготовка"); GlassPanel { Text("Загрузите чистые обои. При необходимости добавьте образец часов для автоматической оценки размера и положения. Настройте шрифт, материал и направление.").padding(.vertical,16) }; SectionTitle("02 / Представление"); GlassPanel { Text("Нажмите одну цифру в сетке. Часы сразу покажут смещённое время. Следующее касание или кнопка громкости запустит перемотку к реальному времени. Выйти: свайп двумя пальцами вниз или свайп вниз от верхнего края.").padding(.vertical,16) }; SectionTitle("03 / Ограничения"); GlassPanel { Text("Системное время не изменяется. На экране представления верхняя панель отрисовывается без второго времени. Заряд и Wi‑Fi берутся из системы; оператор, беззвучный режим и палочки связи задаются во внешнем виде. Для часов достаточно одного образца — вручную сканировать цифры не нужно. Нижние кнопки декоративные. Громкость — экспериментальный режим. Профили хранят настройки, не отдельные обои.").padding(.vertical,16) } } } }
