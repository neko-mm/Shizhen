import AppKit

for n in [16, 32, 128, 256, 512] {
  for s in [1, 2] {
    let w = CGFloat(n * s)
    let im = NSImage(size: NSSize(width: w, height: w))
    im.lockFocus()
    let t = NSAffineTransform()
    t.scale(by: w / 1024)
    t.concat()
    NSGradient(starting: NSColor.systemTeal, ending: NSColor.systemBlue)!.draw(
      in: NSBezierPath(
        roundedRect: NSRect(x: 90, y: 90, width: 844, height: 844), xRadius: 190, yRadius: 190),
      angle: -65)
    NSColor.white.set()
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 390, y: 365))
    p.line(to: NSPoint(x: 390, y: 760))
    p.line(to: NSPoint(x: 720, y: 562))
    p.close()
    p.fill()
    NSBezierPath(
      roundedRect: NSRect(x: 284, y: 245, width: 456, height: 60), xRadius: 30, yRadius: 30
    ).fill()
    im.unlockFocus()
    try! NSBitmapImageRep(data: im.tiffRepresentation!)!.representation(
      using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: "Frame.iconset/icon_\(n)x\(n)\(s==2 ? "@2x":"").png"))
  }
}
