import SwiftUI
import UIKit

let clockStyles = ["Классика","Тонкий","Округлый","Трафарет","С засечками","Моноширинный","Узкий","Широкий"]
func clockWeight(_ n:Double) -> Font.Weight { n < 0.13 ? .ultraLight : n < 0.28 ? .thin : n < 0.42 ? .light : n < 0.57 ? .regular : n < 0.71 ? .medium : n < 0.85 ? .semibold : .bold }
func clockFont(_ c:Config, size:CGFloat) -> Font {
    let weight=clockWeight(c.weight)
    switch c.style {
    case "Тонкий": return .system(size:size,weight:.thin)
    case "Округлый": return .system(size:size,weight:weight,design:.rounded)
    case "С засечками": return .system(size:size,weight:weight,design:.serif)
    case "Моноширинный": return .system(size:size,weight:weight,design:.monospaced)
    default: return .system(size:size,weight:weight)
    }
}
struct ClockGlyph:View {
    var text:String; var config:Config; var size:CGFloat
    var body:some View {
        Group {
            if config.style == "Трафарет" {
                HStack(spacing:size*0.015) { ForEach(Array(text.enumerated()),id:\.offset) { _, char in
                    Text(String(char)).font(clockFont(config,size:size)).monospacedDigit().fixedSize().mask { GeometryReader { g in Rectangle().fill(.white).overlay { if "03689".contains(char) { Rectangle().fill(.black).frame(width:max(1,size*0.033)).blendMode(.destinationOut) } }.compositingGroup() } }
                } }
            } else { Text(text).font(clockFont(config,size:size)).monospacedDigit().fontWidth(config.style == "Узкий" ? .condensed : config.style == "Широкий" ? .expanded : .standard).fixedSize() }
        }.foregroundStyle(.white).lineLimit(1).scaleEffect(x:1,y:config.ratio,anchor:.center)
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
    var glyph:some View { ClockGlyph(text:clock(date),config:c,size:c.size*scale).position(point) }
    var body:some View { ZStack {
        wallpaper
        Text(realDate).font(.system(size:20*scale,weight:.semibold)).foregroundStyle(ink).lineLimit(1).position(x:canvas.width/2,y:max(canvas.height*0.075,point.y-c.size*scale*c.ratio*0.48-20*scale))
        if c.glass {
            ZStack {
                // Wallpaper refraction clipped to the actual numeric glyphs, not a glass capsule.
                wallpaper.distortionEffect(ShaderLibrary.clockRefraction(.float(Float(c.glassPower ?? 0.65)),.float(Float(scale))),maxSampleOffset:CGSize(width:14*scale,height:14*scale)).saturation(1.3).brightness(store.clockDark ? 0.12 : -0.07).mask { glyph }
                ink.opacity(0.18 + (c.glassPower ?? 0.65)*0.18).mask { glyph }
                glyph.foregroundStyle(.white).offset(y:-0.8*scale).mask { glyph }.opacity(0.14)
                LinearGradient(colors:[.white.opacity(0.60),.white.opacity(0.07),.white.opacity(0.02),.white.opacity(0.32)],startPoint:.topLeading,endPoint:.bottomTrailing).mask { glyph }
            }.shadow(color:.black.opacity(0.23),radius:1.5*scale,y:scale).opacity(c.opacity)
        } else { ink.mask { glyph }.opacity(c.opacity) }
        if c.shortcuts { VStack { Spacer(); HStack { shortcut("flashlight.off.fill"); Spacer(); shortcut("camera.fill") }.padding(.horizontal,38*scale).padding(.bottom,55*scale) } }
    }.frame(width:canvas.width,height:canvas.height).clipped() }
    var wallpaper:some View { GeometryReader { g in if let p=store.clean { Image(uiImage:p).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped() } else { Image("MetalBackground").resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped() } }.frame(width:canvas.width,height:canvas.height) }
    func shortcut(_ icon:String)->some View { Image(systemName:icon).font(.system(size:23*scale,weight:.semibold)).foregroundStyle(store.bottomDark ? .white : .black).frame(width:57*scale,height:57*scale).glassEffect(.regular,in:.circle) }
    var realDate:String { let f=DateFormatter(); f.locale=Locale(identifier:"ru_RU"); f.dateFormat="EEE d MMM"; let s=f.string(from:Date()); return s.prefix(1).uppercased()+s.dropFirst() }
    func clock(_ date:Date)->String { let f=DateFormatter(); f.locale=Locale(identifier:"en_US_POSIX"); f.dateFormat=c.format == "24 часа" ? (c.leading ? "HH:mm":"H:mm") : (c.leading ? "hh:mm":"h:mm"); return f.string(from:date) }
}
struct ClockEditor:View {
    @ObservedObject var store:Store; @State private var tab="Размер"; @State private var origin:CGPoint?; @State private var baseSize:Double?
    var body:some View { Page("Настройка часов") {
        GeometryReader { g in ZStack {
            LockFace(store:store,date:Date(),canvas:g.size)
            let c=store.config; let w=min(g.size.width*0.94,c.size*g.size.width/440*3.1); let h=c.size*g.size.width/440*c.ratio*0.82
            ZStack(alignment:.bottomTrailing) {
                RoundedRectangle(cornerRadius:5).stroke(ice,style:StrokeStyle(lineWidth:1.5,dash:[5,3])).contentShape(Rectangle()).gesture(DragGesture().onChanged { v in if origin == nil { origin=CGPoint(x:c.x,y:c.position) }; if let origin { store.config.clockX=min(0.94,max(0.06,origin.x+v.translation.width/g.size.width)); store.config.position=min(0.85,max(0.09,origin.y+v.translation.height/g.size.height)) } }.onEnded {_ in origin=nil; store.refreshColors()})
                Circle().fill(ice).frame(width:24,height:24).overlay { Image(systemName:"arrow.up.left.and.arrow.down.right").font(.system(size:11,weight:.bold)).foregroundStyle(.black) }.offset(x:9,y:9).gesture(DragGesture().onChanged { v in if baseSize == nil { baseSize=c.size }; if let baseSize { store.config.size=min(240,max(34,baseSize+Double(v.translation.width/g.size.width*440/2+v.translation.height/g.size.width*440/2))) } }.onEnded {_ in baseSize=nil})
            }.frame(width:max(50,w),height:max(30,h)).position(x:g.size.width*c.x,y:g.size.height*c.position)
        }.clipShape(RoundedRectangle(cornerRadius:24)) }.aspectRatio(440.0/956,contentMode:.fit).frame(maxWidth:235).frame(maxWidth:.infinity)
        Text("Перетащите часы или потяните за угол").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity)
        Picker("Редактор",selection:$tab) { ForEach(["Размер","Положение","Стиль"],id:\.self) { Text($0) } }.pickerStyle(.segmented)
        if tab == "Размер" { GlassPanel { slider("Размер",$store.config.size,34...240); Line(); slider("Высота цифр",Binding(get:{store.config.ratio},set:{store.config.stretch=$0}),0.7...2.6); Line(); slider("Толщина",$store.config.weight,0...1) } }
        if tab == "Положение" { GlassPanel { slider("По горизонтали",Binding(get:{store.config.x},set:{store.config.clockX=$0}),0.06...0.94); Line(); slider("По вертикали",$store.config.position,0.09...0.85) }.onChange(of:store.config.position) { _,_ in store.refreshColors() } }
        if tab == "Стиль" {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:4),spacing:10) { ForEach(clockStyles,id:\.self) { s in Button { store.config.clockStyle=s } label: { VStack(spacing:5) { ClockGlyph(text:"12",config:styleConfig(s),size:30).frame(height:40); Text(s).font(.system(size:10)).lineLimit(1).minimumScaleFactor(0.6) }.frame(maxWidth:.infinity).padding(.vertical,8).glassEffect(.regular.interactive(),in:.rect(cornerRadius:14)).overlay { RoundedRectangle(cornerRadius:14).strokeBorder(s == store.config.style ? ice : .clear,lineWidth:1.5) } }.buttonStyle(.plain) } }
            GlassPanel { Item("Стекло","drop") { Toggle("",isOn:$store.config.glass).labelsHidden() }; Line(); if store.config.glass { slider("Интенсивность стекла",Binding(get:{store.config.glassPower ?? 0.65},set:{store.config.glassPower=$0}),0...1); Line() }; slider("Прозрачность",$store.config.opacity,0.15...1); Line(); Choice(title:"Цвет",symbol:"paintpalette",choices:["Авто","Белый","Чёрный","Свой"],value:Binding(get:{store.config.mode},set:{store.config.colorMode=$0})); if store.config.mode == "Свой" { ColorPicker("Свой оттенок",selection:Binding(get:{hexColor(store.config.colorHex)},set:{store.config.colorHex=hexString($0)}),supportsOpacity:false).padding(.vertical,12) }; Line(); Item("Ведущий ноль","0.circle") { Toggle("",isOn:$store.config.leading).labelsHidden() } }
        }
        HStack { Button { let defaults=Config(); store.config.size=defaults.size; store.config.position=defaults.position; store.config.clockX=nil; store.config.stretch=nil; store.config.weight=defaults.weight; store.config.opacity=defaults.opacity; store.config.clockStyle=nil; store.config.colorMode=nil; store.config.glass=true; store.config.glassPower=nil; store.refreshColors() } label:{Label("Сброс",systemImage:"arrow.counterclockwise").padding(8)}.buttonStyle(.glass); Spacer(); Button("Готово") { dismiss() }.buttonStyle(.glassProminent) }
    }.tint(ice) }
    @Environment(\.dismiss) private var dismiss
    func styleConfig(_ style:String)->Config { var c=store.config;c.clockStyle=style;c.stretch=1;return c }
    func slider(_ label:String,_ value:Binding<Double>,_ range:ClosedRange<Double>)->some View { VStack(alignment:.leading,spacing:5) { HStack {Text(label).font(.subheadline);Spacer();Text(value.wrappedValue.formatted(.number.precision(.fractionLength(2)))).font(.caption).foregroundStyle(ice)};Slider(value:value,in:range) }.padding(.vertical,10) }
}
struct MaskEditor:View { @ObservedObject var store:Store; var body:some View { Page("Область распознавания") { GeometryReader { g in ZStack(alignment:.topLeading) { if let p=store.photo { Image(uiImage:p).resizable().frame(width:g.size.width,height:g.size.height) } else { Color.black }; Rectangle().stroke(ice,lineWidth:2).background(ice.opacity(0.12)).frame(width:g.size.width*store.config.maskW,height:g.size.height*store.config.maskH).offset(x:g.size.width*store.config.maskX,y:g.size.height*store.config.maskY) }.clipped() }.aspectRatio(440.0/956,contentMode:.fit).frame(maxWidth:220).frame(maxWidth:.infinity); GlassPanel { Text("Положение и размер области").font(.subheadline).padding(.top,12); Slider(value:$store.config.maskX,in:0...0.9); Slider(value:$store.config.maskY,in:0...0.9); Slider(value:$store.config.maskW,in:0.05...1); Slider(value:$store.config.maskH,in:0.05...1); Button("Применить к часам") { store.config.clockX=min(0.95,store.config.maskX+store.config.maskW/2); store.config.position=min(0.85,store.config.maskY+store.config.maskH/2); store.config.size=min(240,max(34,store.config.maskW*440/3)); store.refreshColors() }.buttonStyle(.glass).padding(.bottom,12) } } } }
