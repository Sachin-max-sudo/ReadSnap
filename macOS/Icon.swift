import AppKit
typealias P=NSBezierPath
typealias C=NSColor
func color(_ hex:Int)->C { C(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1) }
let W=C.white
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->P { P(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r) }
func fill(_ path:P,_ c:C){c.setFill();path.fill()}
func grad(_ path:P,_ a:Int,_ b:Int,_ angle:CGFloat = -64){ NSGradient(starting:color(a),ending:color(b))!.draw(in:path,angle:angle) }
func line(_ p:P,_ c:C,_ d:CGFloat){p.lineWidth=d;p.lineCapStyle = .round;p.lineJoinStyle = .round;c.setStroke();p.stroke()}
func path(_ nums:[CGFloat])->P{
 let p=P();var i=0;p.move(to:.init(x:nums[0],y:nums[1]));i=2
 while i<nums.count { if nums[i] == -999 { p.curve(to:.init(x:nums[i+5],y:nums[i+6]),controlPoint1:.init(x:nums[i+1],y:nums[i+2]),controlPoint2:.init(x:nums[i+3],y:nums[i+4]));i+=7 }else{p.line(to:.init(x:nums[i],y:nums[i+1]));i+=2} };return p
}
func waves(_ lengths:[CGFloat],_ x:CGFloat,_ y:CGFloat,_ step:CGFloat,_ w:CGFloat,_ a:Int,_ b:Int){
 for(i,h) in lengths.enumerated(){grad(rect(x+CGFloat(i)*step-w/2,y-h/2,w,h,w/2),a,b)}
}
func icon(_ n:Int,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat){
 NSGraphicsContext.saveGraphicsState()
 let tr=NSAffineTransform();tr.translateX(by:x,yBy:y);tr.scale(by:size/256);tr.concat()
 let tile=rect(0,0,256,256,58)
 NSGraphicsContext.saveGraphicsState()
 let sh=NSShadow();sh.shadowBlurRadius=12*size/256;sh.shadowOffset=NSSize(width:0,height:-6*size/256);sh.shadowColor=color(0x1c1746).withAlphaComponent(0.21);sh.set();fill(tile,W);NSGraphicsContext.restoreGraphicsState()

 grad(tile,0x7444ff,0x23166c)
 for i in 0...3{
 let a=path([48,156,48,182,-999,48,198,58,208,74,208,100,208])
 var t=AffineTransform(translationByX:128,byY:128);t.rotate(byDegrees:CGFloat(90*i));t.translate(x:-128,y:-128);a.transform(using:t);line(a,W,13)
 }
 waves([34,78,120,64,31],76,128,26,17,0xffdc74,0xff655d)
 NSGraphicsContext.restoreGraphicsState()
}
let dir = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
func paint(_ n:Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
    let v=CGFloat(n)
    icon(1,0.094*v,0.094*v,0.812*v)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using:.png,properties:[:])!
}
for s in [16,32,128,256,512] {
    for factor in [1,2] {
        let name = "icon_\(s)x\(s)" + (factor == 2 ? "@2x" : "") + ".png"
        try paint(s*factor).write(to:dir.appendingPathComponent(name))
    }
}
func chunk(_ code:String,_ data:Data) -> Data {
    var length = UInt32(data.count+8).bigEndian
    return Data(code.utf8) + Data(bytes:&length,count:4) + data
}
var body = Data()
for (name,pixels) in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),("ic09",512),("ic10",1024),("ic11",32),("ic12",64),("ic13",256),("ic14",512)] {
    body.append(chunk(name,paint(pixels)))
}
try chunk("icns",body).write(to:dir.deletingLastPathComponent().appendingPathComponent("ReadSnap.icns"))
