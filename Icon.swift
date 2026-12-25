import AppKit
let dir = CommandLine.arguments[1]
for (size,scale) in [16,32,128,256,512].flatMap({ [($0,1),($0,2)] }) {
    let n = size*scale
    let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor { NSColor(srgbRed:r/255,green:g/255,blue:b/255,alpha:1) }
    let tile = NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:185,yRadius:185)
    c.saveGState()
    c.setShadow(offset:CGSize(width:0,height:-12),blur:22,color:NSColor.black.withAlphaComponent(0.24).cgColor)
    color(34,85,199).setFill(); tile.fill()
    c.restoreGState()
    NSGradient(colors:[color(57,49,182),color(29,111,234),color(42,213,216)])!.draw(in:tile,angle:62)
    let roof = NSBezierPath()
    roof.move(to:NSPoint(x:242,y:554))
    roof.line(to:NSPoint(x:512,y:769))
    roof.line(to:NSPoint(x:782,y:554))
    roof.lineWidth = 67
    roof.lineJoinStyle = .round
    roof.lineCapStyle = .round
    NSColor.white.setStroke(); roof.stroke()
    func pane(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ fill:NSColor) {
        fill.setFill()
        NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:29,yRadius:29).fill()
    }
    pane(300,269,174,239,.white)
    pane(508,405,216,103,color(154,255,238))
    pane(508,269,216,103,.white)
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 2 ? "@2x" : ""
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(dir)/icon_\(size)x\(size)\(suffix).png"))
}
