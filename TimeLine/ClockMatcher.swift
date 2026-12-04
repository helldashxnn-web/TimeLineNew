import UIKit

// A conservative silhouette comparison. It is not Apple's private clock renderer.
struct ClockMatch {
    var style: String
    var weight: Double
    var score: Double
}
enum ClockMatcher {
    private static let width = 112, height = 48
    static func match(reference: UIImage, clean: UIImage, region: CGRect, text: String) -> ClockMatch? {
        guard let a=reference.cgImage, let b=clean.cgImage, abs(Double(a.width)/Double(a.height)-Double(b.width)/Double(b.height))<0.015,
              let pa=pixels(a,region), let pb=pixels(b,region) else { return nil }
        let count=width*height
        let raw=(0..<count).map { i -> Double in
            let k=i*4
            return (abs(Double(pa[k])-Double(pb[k]))+abs(Double(pa[k+1])-Double(pb[k+1]))+abs(Double(pa[k+2])-Double(pb[k+2])))/765
        }
        let threshold=max(0.10,(raw.sorted().last ?? 0)*0.27)
        let mask=raw.map{$0>threshold}
        guard let actual=normalize(mask,width,height), mask.filter({$0}).count>count/16 else { return nil }
        var best:ClockMatch?
        for style in ["Классика","Округлый","Трафарет","С засечками","Моноширинный"] {
            for (weight,w) in [(UIFont.Weight.thin,0.2),(.light,0.35),(.regular,0.5),(.medium,0.65),(.semibold,0.78),(.bold,0.95)] {
                guard let target=sample(text,style,weight) else { continue }
                let pairs=zip(actual,target)
                let overlap=pairs.filter{$0.0 && $0.1}.count
                let union=zip(actual,target).filter{$0.0 || $0.1}.count
                let score=Double(overlap)/Double(max(1,union))
                if score > (best?.score ?? 0) { best=ClockMatch(style:style,weight:w,score:score) }
            }
        }
        guard let best, best.score >= 0.46 else { return nil }; return best
    }
    private static func pixels(_ image:CGImage,_ region:CGRect)->[UInt8]? {
        let rect=CGRect(x:region.minX*Double(image.width),y:region.minY*Double(image.height),width:region.width*Double(image.width),height:region.height*Double(image.height)).integral.intersection(CGRect(x:0,y:0,width:image.width,height:image.height))
        guard let crop=image.cropping(to:rect), !rect.isEmpty else {return nil}
        var bytes=[UInt8](repeating:0,count:width*height*4)
        let ok=bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let c=CGContext(data:raw.baseAddress,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return false}
            c.draw(crop,in:CGRect(x:0,y:0,width:width,height:height));return true
        }
        return ok ? bytes : nil
    }
    private static func sample(_ text:String,_ style:String,_ weight:UIFont.Weight)->[Bool]? {
        var font=UIFont.monospacedDigitSystemFont(ofSize:100,weight:weight)
        let design:UIFontDescriptor.SystemDesign? = style == "Округлый" ? .rounded : style == "С засечками" ? .serif : style == "Моноширинный" ? .monospaced : nil
        if let design,let d=font.fontDescriptor.withDesign(design) { font=UIFont(descriptor:d,size:100) }
        let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:UIColor.white]
        let sz=(text as NSString).size(withAttributes:attrs)
        let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true
        let image=UIGraphicsImageRenderer(size:CGSize(width:ceil(sz.width)+8,height:ceil(sz.height)+8),format:format).image { ctx in
            UIColor.black.setFill();ctx.fill(CGRect(origin:.zero,size:CGSize(width:ceil(sz.width)+8,height:ceil(sz.height)+8)))
            (text as NSString).draw(at:CGPoint(x:4,y:4),withAttributes:attrs)
            if style == "Трафарет" { var x:CGFloat=4; for char in text { let w=(String(char) as NSString).size(withAttributes:attrs).width; if "03689".contains(char) { UIColor.black.setFill();ctx.fill(CGRect(x:x+w/2-1.6,y:0,width:3.2,height:sz.height+8)) }; x+=w } }
        }
        guard let cg=image.cgImage,let p=pixels(cg,CGRect(x:0,y:0,width:1,height:1)) else{return nil}
        return normalize((0..<width*height).map{p[$0*4]>100},width,height)
    }
    private static func normalize(_ a:[Bool],_ w:Int,_ h:Int)->[Bool]? {
        let on=a.indices.filter{a[$0]};guard !on.isEmpty else{return nil}
        let xs=on.map{$0%w},ys=on.map{$0/w};let x0=xs.min()!,x1=xs.max()!,y0=ys.min()!,y1=ys.max()!
        guard x1>x0,y1>y0 else{return nil}
        return (0..<width*height).map { i in let x=x0+(i%width)*(x1-x0)/(width-1);let y=y0+(i/width)*(y1-y0)/(height-1);return a[y*w+x] }
    }
}
