import SwiftUI
import UIKit
import Combine

let clockStyles = ["Классика","Тонкий","Округлый","Трафарет","С засечками","Моноширинный","Узкий","Широкий"]
struct ClockGlyph: View {
    var text:String; var config:Config; var size:CGFloat
    var body: some View {
        let geo = clockGeometry(text,config)
        let dims = geo.displaySize(size,ratio:config.ratio)
        geo.shape.fill(.white).frame(width:dims.width,height:dims.height)
    }
}
func hexColor(_ hex:String?) -> Color {
    guard let hex, let value=UInt32(hex.trimmingCharacters(in:CharacterSet(charactersIn:"#")),radix:16) else { return .white }
    return Color(red:Double((value>>16)&255)/255,green:Double((value>>8)&255)/255,blue:Double(value&255)/255)
}
func hexString(_ color:Color) -> String { var r:CGFloat=1,g:CGFloat=1,b:CGFloat=1,a:CGFloat=1; UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a); return String(format:"%02X%02X%02X",Int(r*255),Int(g*255),Int(b*255)) }
struct LockFace: View {
    @ObservedObject var store:Store; var date:Date; var canvas:CGSize
    var c:Config {store.config}
    var ink:Color { c.mode == "Свой" ? hexColor(c.colorHex) : c.mode == "Чёрный" ? .black : c.mode == "Белый" ? .white : store.clockDark ? .white : .black }
    var scale:CGFloat { canvas.width/440 }
    var point:CGPoint { CGPoint(x:canvas.width*c.x,y:canvas.height*c.position) }
    var geometry: ClockGeometry { clockGeometry(clock(date),c) }
    var dimensions: CGSize { geometry.displaySize(c.size*scale,ratio:c.ratio,limit:canvas.width*0.95) }
    var body:some View { ZStack {
        wallpaper
        LockStatus(store:store,canvas:canvas)
        Text(realDate).font(.system(size:20*scale,weight:.semibold)).foregroundStyle(ink).lineLimit(1).position(x:canvas.width/2,y:max(canvas.height*0.075,point.y-dimensions.height/2-19*scale))
        if c.glass {
            // Make the digits read closer to iOS-style liquid glass: material + soft inner glow + crisp edge.
            let shape = geometry.shape
            let power = c.glassPower ?? 0.65
            let tint = ink.opacity(0.07 + power*0.22)
            ZStack {
                Color.clear.frame(width:dimensions.width,height:dimensions.height)
                    .glassEffect(.clear.tint(tint),in:shape)
                shape.fill(ink.opacity(0.08 + power*0.10))
                    .frame(width:dimensions.width,height:dimensions.height)
                shape.stroke(.white.opacity(0.18 + power*0.22), lineWidth:max(0.6,0.9*scale))
                    .frame(width:dimensions.width,height:dimensions.height)
                    .blendMode(.screen)
            }
            .position(point)
        } else {
            geometry.shape.fill(ink.opacity(c.opacity)).frame(width:dimensions.width,height:dimensions.height).position(point)
        }
        if c.shortcuts { VStack { Spacer(); HStack { shortcut("flashlight.off.fill"); Spacer(); shortcut("camera.fill") }.padding(.horizontal,38*scale).padding(.bottom,55*scale) } }
    }.frame(width:canvas.width,height:canvas.height).clipped() }
    var wallpaper:some View { GeometryReader { g in if let p=store.clean { Image(uiImage:p).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped() } else { Image("MetalBackground").resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped() } }.frame(width:canvas.width,height:canvas.height) }
    func shortcut(_ icon:String)->some View { Image(systemName:icon).font(.system(size:23*scale,weight:.semibold)).foregroundStyle(store.bottomDark ? .white : .black).frame(width:57*scale,height:57*scale).glassEffect(.regular,in:.circle) }
    var realDate:String { let f=DateFormatter(); f.locale=Locale(identifier:"ru_RU"); f.dateFormat="EEE d MMM"; let s=f.string(from:Date()); return s.prefix(1).uppercased()+s.dropFirst() }
    func clock(_ date:Date)->String { let f=DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.dateFormat=c.format == "24 часа" ? (c.leading ? "HH:mm":"H:mm") : (c.leading ? "hh:mm":"h:mm"); return f.string(from:date) }
}
// A presentation-only status row. Normal app screens retain the native status bar.
struct LockStatus: View {
    @ObservedObject var store: Store
    var canvas: CGSize
    @State private var battery: Float = UIDevice.current.batteryLevel
    @State private var batteryState: UIDevice.BatteryState = UIDevice.current.batteryState
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    var s: CGFloat { canvas.width / 440 }
    var ink: Color { store.topDark ? .white : .black }
    var percent: Int { max(0, min(100, Int(floor(max(0, battery) * 100)))) }
    var chargeInk: Color { batteryState == .charging ? .green : lowPower ? .yellow : percent <= 20 ? .red : ink }
    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4*s) {
                if !store.config.carrier.isEmpty {
                    Text(store.config.carrier).font(.system(size: 16*s, weight: .medium))
                        .lineLimit(1).minimumScaleFactor(0.65)
                }
                if store.config.showSilent {
                    Image(systemName: "bell.slash.fill").font(.system(size: 14*s, weight: .medium))
                }
            }.frame(width: 122*s, alignment: .leading)
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 6*s) {
                HStack(alignment: .bottom, spacing: 2*s) {
                    ForEach(0..<4, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1.1*s).fill(ink.opacity(i < store.config.bars ? 1 : 0.30))
                            .frame(width: 3.8*s, height: CGFloat(4+i*3)*s)
                    }
                }.frame(height: 15*s, alignment: .bottom)
                if store.wifiActive { Image(systemName: "wifi").font(.system(size: 17*s, weight: .semibold)) }
                batteryIcon
            }.fixedSize()
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 46*s)
        .frame(width: canvas.width)
        .position(x: canvas.width/2, y: canvas.height*0.035)
        .allowsHitTesting(false)
        .onAppear { refreshBattery() }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in refreshBattery() }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in refreshBattery() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in refreshBattery() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in refreshBattery() }
    }
    var batteryIcon: some View {
        HStack(spacing: 1*s) {
            if battery >= 0 {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4*s).fill(ink.opacity(0.30))
                    RoundedRectangle(cornerRadius: 4*s).fill(chargeInk)
                        .frame(width: max(0, 27*s*CGFloat(percent)/100))
                    Text("\(percent)").font(.system(size: 10.5*s, weight: .bold, design: .rounded))
                        .foregroundStyle(ink).frame(width: 27*s, height: 15*s)
                    Text("\(percent)").font(.system(size: 10.5*s, weight: .bold, design: .rounded))
                        .foregroundStyle(store.topDark || lowPower || batteryState == .charging || percent <= 20 ? Color.black : Color.white)
                        .frame(width: 27*s, height: 15*s)
                        .mask(alignment: .leading) { Rectangle().frame(width: 27*s*CGFloat(percent)/100) }
                }.frame(width: 27*s, height: 15*s).clipShape(RoundedRectangle(cornerRadius: 4*s))
                RoundedRectangle(cornerRadius: 1*s).fill(ink.opacity(0.45)).frame(width: 2*s, height: 5*s)
            } else {
                Image(systemName: "battery.0percent").font(.system(size: 19*s, weight: .medium))
            }
        }.accessibilityLabel(battery >= 0 ? "Заряд \(percent) процентов" : "Заряд недоступен")
    }
    func refreshBattery() {
        battery = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
        lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
}
struct ClockEditor:View {
    @ObservedObject var store:Store; @State private var tab="Размер"; @State private var origin:CGPoint?; @State private var baseSize:Double?
    var body:some View { GeometryReader { outer in VStack(spacing:10) {
        GeometryReader { g in ZStack {
            LockFace(store:store,date:Date(),canvas:g.size)
            let c=store.config; let face=LockFace(store:store,date:Date(),canvas:g.size); let w=face.dimensions.width+8; let h=face.dimensions.height+8
            ZStack(alignment:.bottomTrailing) {
                RoundedRectangle(cornerRadius:5).stroke(ice,style:StrokeStyle(lineWidth:1.5,dash:[5,3])).contentShape(Rectangle()).gesture(DragGesture().onChanged { v in if origin == nil { origin=CGPoint(x:c.x,y:c.position) }; if let origin { store.config.clockX=min(0.94,max(0.06,origin.x+v.translation.width/g.size.width)); store.config.position=min(0.85,max(0.09,origin.y+v.translation.height/g.size.height)) } }.onEnded {_ in origin=nil; store.refreshColors()})
                Circle().fill(ice).frame(width:24,height:24).overlay { Image(systemName:"arrow.up.left.and.arrow.down.right").font(.system(size:11,weight:.bold)).foregroundStyle(.black) }.offset(x:9,y:9).gesture(DragGesture().onChanged { v in if baseSize == nil { baseSize=c.size }; if let baseSize { store.config.size=min(240,max(34,baseSize+Double(v.translation.width/g.size.width*440/2+v.translation.height/g.size.width*440/2))) } }.onEnded {_ in baseSize=nil})
            }.frame(width:max(50,w),height:max(30,h)).position(x:g.size.width*c.x,y:g.size.height*c.position)
        }.clipShape(RoundedRectangle(cornerRadius:24)) }.aspectRatio(440.0/956,contentMode:.fit).frame(height:min(365,max(190,outer.size.height*0.44))).frame(maxWidth:.infinity)
        Text("Перетащите часы или потяните за угол").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity)
        Picker("Редактор",selection:$tab) { ForEach(["Размер","Положение","Стиль"],id:\.self) { Text($0) } }.pickerStyle(.segmented)
        ScrollView { VStack(spacing:12) {
        if tab == "Размер" { GlassPanel { slider("Размер",$store.config.size,34...240); Line(); slider("Высота цифр",Binding(get:{store.config.ratio},set:{store.config.stretch=$0}),0.7...2.6); Line(); slider("Толщина",$store.config.weight,0...1) } }
        if tab == "Положение" { GlassPanel { slider("По горизонтали",Binding(get:{store.config.x},set:{store.config.clockX=$0}),0.06...0.94); Line(); slider("По вертикали",$store.config.position,0.09...0.85) }.onChange(of:store.config.position) { _,_ in store.refreshColors() } }
        if tab == "Стиль" {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:4),spacing:10) { ForEach(clockStyles,id:\.self) { s in Button { store.config.clockStyle=s } label: { VStack(spacing:5) { ClockGlyph(text:"08",config:styleConfig(s),size:30).frame(height:40); Text(s).font(.system(size:10)).lineLimit(1).minimumScaleFactor(0.6) }.frame(maxWidth:.infinity).padding(.vertical,8).glassEffect(.regular.interactive(),in:.rect(cornerRadius:14)).overlay { RoundedRectangle(cornerRadius:14).strokeBorder(s == store.config.style ? ice : .clear,lineWidth:1.5) } }.buttonStyle(.plain) } }
            GlassPanel { Picker("Материал",selection:$store.config.glass) { Text("Сплошной").tag(false); Text("Стекло").tag(true) }.pickerStyle(.segmented).padding(.vertical,10); Line(); if store.config.glass { slider("Оттенок стекла",Binding(get:{store.config.glassPower ?? 0.65},set:{store.config.glassPower=$0}),0...1); Line() } else { slider("Непрозрачность",$store.config.opacity,0.15...1); Line() }; Choice(title:"Цвет",symbol:"paintpalette",choices:["Авто","Белый","Чёрный","Свой"],value:Binding(get:{store.config.mode},set:{store.config.colorMode=$0})); if store.config.mode == "Свой" { ColorPicker("Свой оттенок",selection:Binding(get:{hexColor(store.config.colorHex)},set:{store.config.colorHex=hexString($0)}),supportsOpacity:false).padding(.vertical,12) }; Line(); Item("Ведущий ноль","0.circle") { Toggle("",isOn:$store.config.leading).labelsHidden() } }
        }
        }.padding(.bottom,5) }.scrollIndicators(.hidden)
        HStack { Button { let defaults=Config(); store.config.size=defaults.size; store.config.position=defaults.position; store.config.clockX=nil; store.config.stretch=nil; store.config.weight=defaults.weight; store.config.opacity=defaults.opacity; store.config.clockStyle=nil; store.config.colorMode=nil; store.config.glass=true; store.config.glassPower=nil; store.refreshColors() } label:{Label("Сброс",systemImage:"arrow.counterclockwise").padding(8)}.buttonStyle(.glass); Spacer(); Button("Готово") { dismiss() }.buttonStyle(.glassProminent) }
    }.padding(.horizontal,19).padding(.vertical,8) }.background { MetalBackdrop() }.navigationTitle("Настройка часов").navigationBarTitleDisplayMode(.inline).toolbarBackgroundVisibility(.hidden,for:.navigationBar).tint(ice) }
    @Environment(\.dismiss) private var dismiss
    func styleConfig(_ style:String)->Config { var c=store.config;c.clockStyle=style;c.stretch=1;return c }
    func slider(_ label:String,_ value:Binding<Double>,_ range:ClosedRange<Double>)->some View { VStack(alignment:.leading,spacing:5) { HStack {Text(label).font(.subheadline);Spacer();Text(value.wrappedValue.formatted(.number.precision(.fractionLength(2)))).font(.caption).foregroundStyle(ice)};Slider(value:value,in:range) }.padding(.vertical,10) }
}
struct MaskEditor:View { @ObservedObject var store:Store; var body:some View { Page("Область распознавания") { GeometryReader { g in ZStack(alignment:.topLeading) { if let p=store.photo { Image(uiImage:p).resizable().frame(width:g.size.width,height:g.size.height) } else { Color.black }; Rectangle().stroke(ice,lineWidth:2).background(ice.opacity(0.12)).frame(width:g.size.width*store.config.maskW,height:g.size.height*store.config.maskH).offset(x:g.size.width*store.config.maskX,y:g.size.height*store.config.maskY) }.clipped() }.aspectRatio(440.0/956,contentMode:.fit).frame(maxWidth:220).frame(maxWidth:.infinity); GlassPanel { Text("Положение и размер области").font(.subheadline).padding(.top,12); Slider(value:$store.config.maskX,in:0...0.9); Slider(value:$store.config.maskY,in:0...0.9); Slider(value:$store.config.maskW,in:0.05...1); Slider(value:$store.config.maskH,in:0.05...1); Button("Применить к часам") { store.config.clockX=min(0.95,store.config.maskX+store.config.maskW/2); store.config.position=min(0.85,store.config.maskY+store.config.maskH/2); store.config.size=min(240,max(34,store.config.maskW*440/3)); store.refreshColors() }.buttonStyle(.glass).padding(.bottom,12) } } } }
