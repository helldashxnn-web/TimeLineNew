import SwiftUI
import UIKit
import CoreText

// One outline renderer for solid, native glass, the editor, and the matcher.
struct ClockOutline: Shape {
    var outline: Path
    var naturalSize: CGSize
    func path(in rect: CGRect) -> Path {
        guard naturalSize.width > 0, naturalSize.height > 0 else { return Path() }
        return outline.applying(CGAffineTransform(scaleX: rect.width/naturalSize.width, y: rect.height/naturalSize.height))
            .applying(CGAffineTransform(translationX: rect.minX, y: rect.minY))
    }
}
struct ClockGeometry {
    var outline: Path
    var size: CGSize
    var shape: ClockOutline { ClockOutline(outline: outline, naturalSize: size) }
    func displaySize(_ fontSize: CGFloat, ratio: CGFloat, limit: CGFloat = .greatestFiniteMagnitude) -> CGSize {
        let h = fontSize * 0.75 * ratio
        let w = fontSize * 0.75 * size.width / max(1,size.height)
        let k = min(1, limit/max(1,w))
        return CGSize(width:w*k,height:h*k)
    }
}
func nativeClockFont(_ c: Config) -> CTFont {
    let weights: [UIFont.Weight] = [.ultraLight,.thin,.light,.regular,.medium,.semibold,.bold,.heavy]
    let w = weights[min(7,max(0,Int((c.weight*7).rounded())))]
    var font = c.style == "Моноширинный" ? UIFont.monospacedDigitSystemFont(ofSize:100,weight:w) : UIFont.systemFont(ofSize:100,weight:w)
    if c.style == "Тонкий" { font = UIFont.systemFont(ofSize:100,weight:weights[min(4,max(0,Int((c.weight*4).rounded())))]) }
    let design: UIFontDescriptor.SystemDesign? = c.style == "Округлый" ? .rounded : c.style == "С засечками" ? .serif : c.style == "Моноширинный" ? .monospaced : nil
    if let design, let desc = font.fontDescriptor.withDesign(design) { font = UIFont(descriptor:desc,size:100) }
    return CTFontCreateWithName(font.fontName as CFString,100,nil)
}
func clockGeometry(_ text: String, _ c: Config) -> ClockGeometry {
    var all = Path(); var x: CGFloat = 0
    if c.style == "Трафарет" {
        for char in text {
            let item = stencilGlyph(char,weight:c.weight)
            all.addPath(item.0,transform:CGAffineTransform(translationX:x,y:0))
            x += item.1 + 8
        }
    } else {
        let font = nativeClockFont(c)
        let widthFactor: CGFloat = c.style == "Узкий" ? 0.76 : c.style == "Широкий" ? 1.19 : 1
        for char in text {
            guard let code = String(char).utf16.first else { continue }
            var uni = code; var glyph: CGGlyph = 0
            guard CTFontGetGlyphsForCharacters(font,&uni,&glyph,1), let p = CTFontCreatePathForGlyph(font,glyph,nil) else { continue }
            let path = Path(p).applying(CGAffineTransform(scaleX:widthFactor,y:-1))
            let box = path.boundingRect
            all.addPath(path,transform:CGAffineTransform(translationX:x-box.minX,y:0))
            x += box.width + (char == ":" ? 9 : 8)
        }
    }
    let b = all.boundingRect
    guard !b.isNull,b.width>0,b.height>0 else { return ClockGeometry(outline:Path(),size:CGSize(width:1,height:1)) }
    return ClockGeometry(outline:all.applying(CGAffineTransform(translationX:-b.minX,y:-b.minY)),size:b.size)
}

// Drawn specifically for a segmented, proportional clock face. It is an approximation,
// not Apple's private font. Stroke widths change without stretching the slit itself.
private func stencilGlyph(_ char: Character, weight: Double) -> (Path, CGFloat) {
    let t: CGFloat = 7 + 10 * min(1,max(0,weight))
    let gap: CGFloat = 5
    let lo=t/2, hi=100-t/2, left=t/2, right=69-t/2, mid:CGFloat=34.5
    var p=Path()
    func move(_ x:CGFloat,_ y:CGFloat) { p.move(to:CGPoint(x:x,y:y)) }
    func line(_ x:CGFloat,_ y:CGFloat) { p.addLine(to:CGPoint(x:x,y:y)) }
    func curve(_ x:CGFloat,_ y:CGFloat,_ x1:CGFloat,_ y1:CGFloat,_ x2:CGFloat,_ y2:CGFloat) { p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:x1,y:y1),control2:CGPoint(x:x2,y:y2)) }
    func finish(_ w:CGFloat) -> (Path,CGFloat) { (p.strokedPath(StrokeStyle(lineWidth:t,lineCap:.butt,lineJoin:.round)),w) }
    switch char {
    case "0":
        move(mid-gap/2,lo); curve(left,50,left,lo,left,27); curve(mid-gap/2,hi,left,73,left,hi)
        move(mid+gap/2,lo); curve(right,50,right,lo,right,27); curve(mid+gap/2,hi,right,73,right,hi)
    case "1":
        var q=Path(); q.addRoundedRect(in:CGRect(x:28,y:0,width:t,height:100),cornerSize:CGSize(width:1.6,height:1.6))
        var flag=Path(); flag.move(to:CGPoint(x:2,y:18)); flag.addLine(to:CGPoint(x:22,y:5)); flag.addLine(to:CGPoint(x:22,y:5+t)); flag.addLine(to:CGPoint(x:2,y:18+t)); flag.closeSubpath(); q.addPath(flag); return(q,28+t)
    case "2":
        move(left,27); curve(mid-gap/2,lo,left,15,20,lo)
        move(mid+gap/2,lo); curve(right,25,55,lo,right,12); curve(45,53,right,38,57,44); line(left,hi); line(right,hi)
    case "3":
        move(left,27); curve(mid-gap/2,lo,left,12,22,lo)
        move(mid+gap/2,lo); curve(right,25,56,lo,right,12); curve(mid+gap/2,50,right,39,55,50); line(mid-8,50)
        move(mid+gap/2,50); curve(right,75,55,50,right,61); curve(mid+gap/2,hi,right,90,54,hi)
        move(mid-gap/2,hi); curve(left,75,20,hi,left,90)
    case "4":
        move(49,lo); line(left,64); line(right,64); move(51,lo); line(51,hi)
    case "5":
        move(right,lo); line(left,lo); line(left,44); line(mid-gap/2,44)
        move(mid+gap/2,44); curve(right,72,54,44,right,54); curve(mid+gap/2,hi,right,89,55,hi)
        move(mid-gap/2,hi); curve(left,77,18,hi,left,90)
    case "6":
        move(mid-gap/2,lo); curve(left,57,left,lo,left,35); curve(mid-gap/2,hi,left,84,17,hi)
        move(mid+gap/2,hi); curve(right,72,55,hi,right,88); curve(mid+gap/2,44,right,56,55,44)
        move(mid-gap/2,44); curve(left,70,19,44,left,57)
        move(mid+gap/2,lo); curve(right,24,55,lo,right,13)
    case "7":
        move(left,lo); line(right,lo); line(25,hi)
    case "8":
        move(mid-gap/2,lo); curve(left+2,27,left+2,lo,left+2,13); curve(mid-gap/2,48,left+2,40,20,48)
        move(mid+gap/2,lo); curve(right-2,27,right-2,lo,right-2,13); curve(mid+gap/2,48,right-2,40,50,48)
        move(mid-gap/2,48); curve(left,74,19,48,left,59); curve(mid-gap/2,hi,left,91,19,hi)
        move(mid+gap/2,48); curve(right,74,50,48,right,59); curve(mid+gap/2,hi,right,91,50,hi)
    case "9":
        move(mid-gap/2,lo); curve(left,30,left,lo,left,13); curve(mid-gap/2,56,left,46,19,56)
        move(mid+gap/2,lo); curve(right,43,right,lo,right,22); curve(mid+gap/2,hi,right,70,right,hi)
        move(mid+gap/2,56); curve(right,30,55,56,right,43)
        move(mid-gap/2,hi); curve(left,76,19,hi,left,90)
    case ":":
        var q=Path(); let d=t*0.9
        q.addEllipse(in:CGRect(x:0,y:24-d/2,width:d,height:d)); q.addEllipse(in:CGRect(x:0,y:76-d/2,width:d,height:d)); return(q,d)
    default: return(Path(),35)
    }
    return finish(69)
}
