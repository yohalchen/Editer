import AppKit
let dir = "build/AppIcon.iconset"
try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
for scale in [1,2] {
    for size in [16,32,128,256,512] {
        let px = size*scale
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:px,pixelsHigh:px,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
        let transform = NSAffineTransform()
        transform.scale(by:CGFloat(px)/1024)
        transform.concat()
        let box = NSBezierPath(roundedRect:NSRect(x:92,y:92,width:840,height:840),xRadius:185,yRadius:185)
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width:0,height:-12)
        shadow.shadowBlurRadius = 24
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.set()
        NSColor.black.setFill();box.fill()
        NSShadow().set()
        NSGradient(starting:NSColor(srgbRed:0.21,green:0.24,blue:0.28,alpha:1),ending:NSColor(srgbRed:0.075,green:0.09,blue:0.12,alpha:1))!.draw(in:box,angle:-90)
        NSColor.white.withAlphaComponent(0.22).setStroke()
        box.lineWidth = 6;box.stroke()
        func stroke(_ points:[NSPoint],_ color:NSColor){
            let path = NSBezierPath()
            path.move(to:points[0])
            for p in points.dropFirst(){path.line(to:p)}
            path.lineWidth = 68;path.lineJoinStyle = .round;path.lineCapStyle = .round
            color.setStroke();path.stroke()
        }
        let mint = NSColor(srgbRed:0.17,green:0.9,blue:0.64,alpha:1)
        stroke([NSPoint(x:350,y:646),NSPoint(x:214,y:512),NSPoint(x:350,y:378)],mint)
        stroke([NSPoint(x:674,y:646),NSPoint(x:810,y:512),NSPoint(x:674,y:378)],mint)
        stroke([NSPoint(x:450,y:282),NSPoint(x:574,y:742)],.white)
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:dir+"/icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"))
    }
}
