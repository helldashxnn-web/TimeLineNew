import UIKit
import SwiftUI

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
        for style in clockStyles {
            for w in [0.08,0.16,0.24,0.32,0.40,0.50,0.60,0.70,0.80,0.90,0.98] {
                guard let target=sample(text,style,w) else { continue }
                let pairs=zip(actual,target)
                let overlap=pairs.filter{$0.0 && $0.1}.count
                let union=zip(actual,target).filter{$0.0 || $0.1}.count
                let rawScore=Double(overlap)/Double(max(1,union))
                let score = rawScore + (style == "Трафарет" ? 0.018 : 0)
                if score > (best?.score ?? 0) { best=ClockMatch(style:style,weight:w,score:score) }
            }
        }
        guard let best, best.score >= 0.40 else { return nil }; return best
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
    private static func sample(_ text:String,_ style:String,_ weight:Double)->[Bool]? {
        var c=Config(); c.clockStyle=style; c.weight=weight
        let geo=clockGeometry(text,c)
        let format=UIGraphicsImageRendererFormat(); format.scale=1; format.opaque=true
        let image=UIGraphicsImageRenderer(size:CGSize(width:width,height:height),format:format).image { ctx in
            UIColor.black.setFill(); ctx.fill(CGRect(x:0,y:0,width:width,height:height))
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.addPath(geo.shape.path(in:CGRect(x:2,y:2,width:width-4,height:height-4)).cgPath)
            ctx.cgContext.fillPath()
        }
        guard let cg=image.cgImage,let p=pixels(cg,CGRect(x:0,y:0,width:1,height:1)) else { return nil }
        return normalize((0..<width*height).map{p[$0*4]>100},width,height)
    }
    private static func normalize(_ a:[Bool],_ w:Int,_ h:Int)->[Bool]? {
        let on=a.indices.filter{a[$0]};guard !on.isEmpty else{return nil}
        let xs=on.map{$0%w},ys=on.map{$0/w};let x0=xs.min()!,x1=xs.max()!,y0=ys.min()!,y1=ys.max()!
        guard x1>x0,y1>y0 else{return nil}
        return (0..<width*height).map { i in let x=x0+(i%width)*(x1-x0)/(width-1);let y=y0+(i/width)*(y1-y0)/(height-1);return a[y*w+x] }
    }
}
